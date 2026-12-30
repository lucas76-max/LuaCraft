-- LuaCraft
-- Bridge between the native C++ main menu and the Lua main menu data/actions.
-- SPDX-License-Identifier: LGPL-2.1-or-later
--
-- Returns a function `luacraft_call(func, argjson)` that returns a JSON string.
-- It reuses the same globals and helpers as the Lua menu (menudata, pkgmgr,
-- serverlistmgr, gamedata), so no menu logic is duplicated.

local function bridge_factory(tv_main)
	local function reply(data)
		return core.write_json(data or {}, true)
	end

	local function decode(argjson)
		if not argjson or argjson == "" then
			return {}
		end
		local ok, res = pcall(core.parse_json, argjson)
		if ok and type(res) == "table" then
			return res
		end
		return {}
	end

	local function tab_by_name(name)
		for _, t in ipairs(tv_main.tablist) do
			if t.name == name then
				return t
			end
		end
	end

	local function setting(name)
		return core.settings:get(name) or ""
	end

	----------------------------------------------------------------------------
	-- Multiplayer
	----------------------------------------------------------------------------
	local function server_key(s)
		return tostring(s.address) .. ":" .. tostring(s.port)
	end

	local function online_list()
		local favs = serverlistmgr.get_favorites() or {}
		local public = serverlistmgr.servers or {}
		local by_key = {}
		local list = {}

		-- Public servers first: they carry the live player count and description.
		for _, server in ipairs(public) do
			if server.address then
				local port = tonumber(server.port) or 30000
				local entry = {
					name = server.name or (tostring(server.address) .. ":" .. tostring(port)),
					address = tostring(server.address),
					port = port,
					players = tonumber(server.clients) or 0,
					max_players = tonumber(server.max_clients) or 0,
					ping = tonumber(server.ping) or -1,
					description = server.description or "",
					url = server.url or "",
					favorite = false,
					compatible = true,
				}
				local key = server_key(entry)
				if not by_key[key] then
					by_key[key] = entry
					list[#list + 1] = entry
				end
				if server.proto_min or server.proto_max then
					if not is_server_protocol_compat(server.proto_min, server.proto_max) then
						entry.compatible = false
					end
				end
			end
		end

		-- Favorites: mark them, or add them if they are not in the public list.
		for _, fav in ipairs(favs) do
			if fav.address then
				local port = tonumber(fav.port) or 30000
				local key = tostring(fav.address) .. ":" .. tostring(port)
				local entry = by_key[key]
				if not entry then
					entry = {
						name = fav.name or (tostring(fav.address) .. ":" .. tostring(port)),
						address = tostring(fav.address),
						port = port,
						players = 0,
						max_players = 0,
						ping = -1,
						description = fav.description or "",
						url = "",
						favorite = true,
						compatible = true,
					}
					by_key[key] = entry
					list[#list + 1] = entry
				end
				entry.favorite = true
			end
		end

		-- Highest player count first; ties: favorites first, then name.
		table.sort(list, function(a, b)
			if a.players ~= b.players then
				return a.players > b.players
			end
			if a.favorite ~= b.favorite then
				return a.favorite
			end
			return a.name:lower() < b.name:lower()
		end)

		-- Cap the list to keep the native list fast.
		if #list > 200 then
			for i = #list, 201, -1 do
				list[i] = nil
			end
		end

		-- Saved logins are only sent to the menu when the user enabled
		-- password saving. They are kept in the encrypted vault.
		local remember = core.settings:get_bool("lp_remember_passwords") and true or false
		local logins = {}
		local logins_mod = rawget(_G, "lp_logins")
		if remember and logins_mod then
			for _, e in ipairs(logins_mod.list_full()) do
				local accounts = {}
				for _, a in ipairs(e.accounts or {}) do
					accounts[#accounts + 1] = {
						name = a.name or "",
						password = a.password or "",
					}
				end
				logins[string.lower(e.address) .. ":" .. tostring(e.port)] = {
					name = e.name or "",
					password = e.password or "",
					accounts = accounts,
				}
			end
		end

		return reply({
			servers = list,
			name = setting("name"),
			address = setting("address"),
			port = setting("remote_port"),
			remember = remember,
			logins = logins,
		})
	end

	local function online_remember(arg)
		core.settings:set_bool("lp_remember_passwords", arg.value and true or false)
		core.settings:write()
		return reply({
			remember = core.settings:get_bool("lp_remember_passwords") and true or false,
		})
	end

	local function find_server(address, port)
		local key = tostring(address) .. ":" .. tostring(port)
		for _, s in ipairs(serverlistmgr.get_favorites() or {}) do
			if s.address and server_key(s) == key then
				return s
			end
		end
		for _, s in ipairs(serverlistmgr.servers or {}) do
			if s.address and server_key(s) == key then
				return s
			end
		end
		return { address = address, port = tonumber(port) or 30000 }
	end

	local function online_favorite(arg)
		local address = arg.address
		local port = tonumber(arg.port) or 30000
		if not address or address == "" then
			return reply({})
		end
		if arg.favorite then
			serverlistmgr.add_favorite(find_server(address, port))
		else
			serverlistmgr.delete_favorite({ address = address, port = port })
		end
		return reply({})
	end

	local function online_join(arg)
		local address = (arg.address or ""):trim()
		local port = tonumber(arg.port)
		local name = (arg.name or ""):trim()
		local password = arg.password or ""
		if address == "" or not port or port < 1 or port > 65535 then
			return reply({ error = "invalid" })
		end
		if name ~= "" then
			core.settings:set("name", name)
		end
		-- Save the login only after the user accepted password saving.
		local logins_mod = rawget(_G, "lp_logins")
		if logins_mod and core.settings:get_bool("lp_remember_passwords") then
			logins_mod.save(address, port, name, password)
		end
		serverlistmgr.add_favorite({ address = address, port = port })
		core.settings:set("address", address)
		core.settings:set("remote_port", port)

		gamedata.mode = "join"
		gamedata.playername = name
		gamedata.password = password
		gamedata.address = address
		gamedata.port = port
		gamedata.allow_login_or_register = "any"
		gamedata.selected_world = 0
		core.start()
		return reply({})
	end

	----------------------------------------------------------------------------
	-- Solo & Hosting
	----------------------------------------------------------------------------
	local function local_list()
		pkgmgr.load_all()
		local titles = {}
		local games = {}
		for _, g in ipairs(pkgmgr.games or {}) do
			titles[g.id] = g.title or g.id
			games[#games + 1] = { id = g.id, title = g.title or g.id }
		end
		local worlds = {}
		for i, w in ipairs(core.get_worlds() or {}) do
			worlds[#worlds + 1] = {
				index = i,
				name = w.name or "?",
				gameid = w.gameid or "",
				game = titles[w.gameid] or w.gameid or "",
			}
		end
		return reply({
			worlds = worlds,
			games = games,
			name = setting("name"),
			port = setting("port"),
			last = tonumber(setting("mainmenu_last_selected_world")) or 0,
		})
	end

	local function local_play(arg)
		local index = tonumber(arg.index) or 0
		local worlds = core.get_worlds() or {}
		local world = worlds[index]
		if not world then
			return reply({ error = "noworld" })
		end
		local name = (arg.name or ""):trim()
		local password = arg.password or ""
		local port = arg.port or setting("port")
		local host = arg.host and true or false

		core.settings:set("mainmenu_last_selected_world", index)
		if name ~= "" then
			core.settings:set("name", name)
		end
		local game_obj = pkgmgr.find_by_gameid(world.gameid)
		if game_obj then
			core.settings:set("menu_last_game", game_obj.id)
		end
		core.settings:set_bool("enable_server", host)

		gamedata.selected_world = index
		if host then
			gamedata.mode = "host"
			gamedata.playername = name
			gamedata.password = password
			gamedata.port = port
			gamedata.address = ""
			core.settings:set("port", port)
		else
			gamedata.mode = "singleplayer"
			gamedata.playername = name
			gamedata.password = ""
			gamedata.port = port
			gamedata.address = ""
		end
		core.start()
		return reply({})
	end

	local function local_delete(arg)
		local index = tonumber(arg.index) or 0
		local err = core.delete_world(index)
		return reply({ error = err })
	end

	local function local_create(arg)
		local name = (arg.name or ""):trim()
		local gameid = arg.gameid or ""
		if name == "" then
			return reply({ error = "noname" })
		end
		if gameid == "" then
			return reply({ error = "nogame" })
		end
		local err = core.create_world(name, gameid, {})
		return reply({ error = err })
	end

	----------------------------------------------------------------------------
	-- Content & Mods
	----------------------------------------------------------------------------
	local function content_list(arg)
		pkgmgr.load_all()
		local kind = arg.kind or "games"
		local list = {}
		local function add(p)
			list[#list + 1] = {
				name = p.name or "",
				title = p.title or p.name or "",
				type = p.type or "",
				path = p.path or "",
				description = p.description or "",
				author = p.author or "",
				enabled = p.enabled and true or false,
				order = tonumber(p.order) or 0,
				is_modpack = p.is_modpack and true or false,
			}
		end
		if kind == "games" then
			for _, p in ipairs(pkgmgr.games or {}) do
				add(p)
			end
		elseif kind == "txps" then
			for _, p in ipairs(pkgmgr.texture_packs or {}) do
				add(p)
			end
			table.sort(list, function(a, b)
				if a.enabled ~= b.enabled then
					return a.enabled
				end
				if a.enabled then
					return a.order < b.order
				end
				return a.title:lower() < b.title:lower()
			end)
		else
			for _, p in ipairs(pkgmgr.global_mods and pkgmgr.global_mods:get_list() or {}) do
				add(p)
			end
		end
		return reply({ packages = list, kind = kind })
	end

	local function content_toggle(arg)
		local path = arg.path
		if not path or path == "" then
			return reply({})
		end
		pkgmgr.set_texture_pack_enabled(path, arg.enable and true or false)
		pkgmgr.reload_texture_packs()
		mm_game_theme.init()
		mm_game_theme.set_engine()
		return reply({})
	end

	local function content_move(arg)
		local path = arg.path
		if not path or path == "" then
			return reply({})
		end
		pkgmgr.move_texture_pack(path, tonumber(arg.delta) or 0)
		pkgmgr.reload_texture_packs()
		return reply({})
	end

	local function content_uninstall(arg)
		local path = arg.path
		local ptype = arg.type or "mod"
		if not path or path == "" or (core.may_modify_path and not core.may_modify_path(path)) then
			return reply({})
		end
		if not core.delete_dir(path) then
			return reply({ error = "delete_failed" })
		end
		pkgmgr.reload_by_type(ptype)
		if ptype == "txp" then
			mm_game_theme.init()
			mm_game_theme.set_engine()
		end
		return reply({})
	end

	----------------------------------------------------------------------------
	-- Open a classic dialog (temporary fallback for the remaining dialogs)
	----------------------------------------------------------------------------
	local function open_classic(arg)
		local name = arg.tab or "online"
		local tab = tab_by_name(name)
		if not tab then
			return reply({})
		end
		tv_main:set_tab(name)
		if arg.dialog and tab.button_handler then
			tab.button_handler(tv_main, { [arg.dialog] = "true" }, name, tab.tabdata)
		end
		ui.update()
		return reply({})
	end

	local function open_classic_fallback()
		-- Classic settings dialog with the LuaCraft style, opened above the
		-- native menu.
		local dlg = create_settings_dlg()
		dlg:set_parent(tv_main)
		tv_main:hide()
		dlg:show()
		ui.update()
		return reply({})
	end

	local function ui_state()
		-- Tells the C++ side whether a classic Lua dialog is shown above the
		-- native main menu (settings, ContentDB, package page, error box...).
		local dialog = ""
		for _, v in pairs(ui.childlist or {}) do
			if v.type == "toplevel" and not v.hidden and v.name ~= "maintab" then
				dialog = v.name
				break
			end
		end
		return reply({
			dialog = dialog,
			overridden = (ui.overridden and true) or false,
		})
	end

	local function settings_model(arg)
		local api = rawget(_G, "lp_settings")
		if not api then
			return reply({ error = "unavailable" })
		end
		return reply(api.model(arg))
	end

	local function settings_action(arg)
		local api = rawget(_G, "lp_settings")
		if not api then
			return reply({ error = "unavailable" })
		end
		local fields = arg.fields or {}
		if fields.back then
			fields.back = nil
		end
		return reply(api.action(fields))
	end

	local handlers = {
		open_settings = open_classic_fallback,
		settings_model = settings_model,
		settings_action = settings_action,
		ui_state = ui_state,
		online_list = function() return online_list() end,
		online_refresh = function() serverlistmgr.sync(); return reply({}) end,
		online_select = function(arg)
			core.settings:set("address", arg.address or "")
			core.settings:set("remote_port", arg.port or "")
			return reply({})
		end,
		online_favorite = online_favorite,
		online_join = online_join,
		online_remember = online_remember,
		local_list = function() return local_list() end,
		local_play = local_play,
		local_delete = local_delete,
		local_create = local_create,
		content_list = content_list,
		content_toggle = content_toggle,
		content_move = content_move,
		content_uninstall = content_uninstall,
		open_classic = open_classic,
	}

	return function(func, argjson)
		local handler = handlers[func]
		if not handler then
			return reply({ error = "unknown" })
		end
		local arg = decode(argjson)
		local ok, res = pcall(handler, arg)
		if not ok then
			core.log("error", "LuaCraft bridge: " .. tostring(res))
			return reply({ error = tostring(res) })
		end
		return res or "{}"
	end
end

return bridge_factory
