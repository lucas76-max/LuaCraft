-- Luanti
-- Copyright (C) 2014 sapier
-- SPDX-License-Identifier: LGPL-2.1-or-later

local function get_sorted_servers()
	local servers = {
		fav = {},
		public = {},
		incompatible = {}
	}

	local favs = serverlistmgr.get_favorites()
	local taken_favs = {}
	local result = menudata.search_result or serverlistmgr.servers
	for _, server in ipairs(result) do
		server.is_favorite = false
		for index, fav in ipairs(favs) do
			if server.address == fav.address and server.port == fav.port then
				taken_favs[index] = true
				server.is_favorite = true
				break
			end
		end
		server.is_compatible = is_server_protocol_compat(server.proto_min, server.proto_max)
		if server.is_favorite then
			table.insert(servers.fav, server)
		elseif server.is_compatible then
			table.insert(servers.public, server)
		else
			table.insert(servers.incompatible, server)
		end
	end

	if not menudata.search_result then
		for index, fav in ipairs(favs) do
			if not taken_favs[index] then
				table.insert(servers.fav, fav)
			end
		end
	end

	return servers
end

local function is_selected_fav(server)
	local address = core.settings:get("address")
	local port = tonumber(core.settings:get("remote_port"))

	for _, fav in ipairs(serverlistmgr.get_favorites()) do
		if address == fav.address and port == fav.port then
			return true
		end
	end
	return false
end

-- Persists the selected server in the "address" and "remote_port" settings

local function set_selected_server(server)
	if server == nil then -- reset selection
		core.settings:remove("address")
		core.settings:remove("remote_port")
		return
	end
	local address = server.address
	local port    = server.port

	if address and port then
		core.settings:set("address", address)
		core.settings:set("remote_port", port)
	end
end

local function find_selected_server()
	local address = core.settings:get("address")
	local port = tonumber(core.settings:get("remote_port"))
	for _, server in ipairs(serverlistmgr.servers) do
		if server.address == address and server.port == port then
			return server
		end
	end
	for _, server in ipairs(serverlistmgr.get_favorites()) do
		if server.address == address and server.port == port then
			return server
		end
	end
end

local function server_icon_button(x, y, tex_name, btn_name, tooltip)
	return lp_theme.icon_button(btn_name, x, y, 0.4, tex_name, tooltip)
end

local function get_formspec(tabview, name, tabdata)
	-- Update the cached supported proto info,
	-- it may have changed after a change by the settings menu.
	common_update_cached_supp_proto()

	if not tabdata.search_for then
		tabdata.search_for = ""
	end

	local lp = lp_theme
	local C = lp.C
	local t = defaulttexturedir
	local fs = {}
	local function add(s)
		fs[#fs + 1] = s
	end

	add(lp.heading(fgettext("Multiplayer"),
		fgettext("Join public servers or connect directly by address.")))

	----------------------------------------------------------------------------
	-- Left card: server browser
	----------------------------------------------------------------------------
	add(lp.bg(0, lp.CARD_Y, 7.72, lp.CARD_H, "card"))
	add(lp.micro(0.3, 1.74, fgettext("Search servers")))

	-- Search field
	add("background9[" .. lp.rect(0.28, 1.98, 5.5, 0.58) .. ";" ..
		lp.tex("lp_field.png") .. ";false;12]")
	add("field[0.44,2.05;5.18,0.44;te_search;;" .. lp.esc(tabdata.search_for) .. "]")
	add("tooltip[te_search;" .. lp.esc(table.concat({
		fgettext("Possible filters"),
		"game:<name>",
		"mod:<name>",
		"player:<name>",
		"sort:[-](name|relevance|players|mods|uptime|ping|lag)",
	}, "\n")) .. "]")
	add("field_enter_after_edit[te_search;true]")

	-- Search / clear / refresh icon buttons
	add(lp.icon_button_style("btn_mp_search,btn_mp_clear,btn_mp_refresh", 2))
	add("image_button[" .. lp.rect(5.9, 2.0, 0.54, 0.54) .. ";" ..
		lp.esc(t .. "lp_icon_search.png") .. ";btn_mp_search;]")
	add("image_button[" .. lp.rect(6.42, 2.0, 0.54, 0.54) .. ";" ..
		lp.esc(t .. "lp_icon_close.png") .. ";btn_mp_clear;]")
	add("image_button[" .. lp.rect(6.94, 2.0, 0.54, 0.54) .. ";" ..
		lp.esc(t .. "lp_icon_refresh.png") .. ";btn_mp_refresh;]")
	add("tooltip[btn_mp_search;" .. fgettext("Search") .. "]")
	add("tooltip[btn_mp_clear;" .. fgettext("Clear") .. "]")
	-- TRANSLATORS: As in 'reload'/'check again'
	add("tooltip[btn_mp_refresh;" .. fgettext("Refresh") .. "]")

	-- Server table
	add("style_type[table;font_size=*0.92]")
	add("tableoptions[background=#0D0D0D;border=false;highlight=#1F1F1F;" ..
		"highlight_text=#FFFFFF;color=#CFCFCF]")
	add("tablecolumns[" ..
		-- TRANSLATORS: Also known as "latency"
		"image,tooltip=" .. fgettext("Ping") .. "," ..
		"0=" .. lp.esc(t .. "blank.png") .. "," ..
		"1=" .. lp.esc(t .. "lp_ping_4.png") .. "," ..
		"2=" .. lp.esc(t .. "lp_ping_3.png") .. "," ..
		"3=" .. lp.esc(t .. "lp_ping_2.png") .. "," ..
		"4=" .. lp.esc(t .. "lp_ping_1.png") .. "," ..
		"5=" .. lp.esc(t .. "lp_icon_star.png") .. "," ..
		"6=" .. lp.esc(t .. "lp_icon_public.png") .. "," ..
		"7=" .. lp.esc(t .. "lp_icon_incompatible.png") .. ";" ..
		"color,span=1;" ..
		"text,align=inline;" ..
		"color,span=1;" ..
		"text,align=inline,width=3.05;" ..
		"image,tooltip=" .. fgettext("Creative mode") .. "," ..
		"0=" .. lp.esc(t .. "blank.png") .. "," ..
		"1=" .. lp.esc(t .. "lp_flag_creative.png") .. "," ..
		"align=inline,padding=0.1,width=0.7;" ..
		-- TRANSLATORS: PvP = Player versus Player
		"image,tooltip=" .. fgettext("Damage / PvP") .. "," ..
		"0=" .. lp.esc(t .. "blank.png") .. "," ..
		"1=" .. lp.esc(t .. "lp_flag_damage.png") .. "," ..
		"2=" .. lp.esc(t .. "lp_flag_pvp.png") .. "," ..
		"align=inline,padding=0.1,width=0.8;" ..
		"color,align=inline,span=1;" ..
		"text,align=inline,width=0.95,padding=0.3]")

	local servers = get_sorted_servers()

	local dividers = {
		fav = "5,#FFFFFF," .. fgettext("Favorites") .. ",,,0,0,,",
		public = "6,#BDBDBD," .. fgettext("Public Servers") .. ",,,0,0,,",
		incompatible = "7,#777777," .. fgettext("Incompatible Servers") .. ",,,0,0,,"
	}
	local order = {"fav", "public", "incompatible"}

	tabdata.lookup = {} -- maps row number to server
	local rows = {}
	for _, section in ipairs(order) do
		local section_servers = servers[section]
		if next(section_servers) ~= nil then
			rows[#rows + 1] = dividers[section]
			for _, server in ipairs(section_servers) do
				tabdata.lookup[#rows + 1] = server
				rows[#rows + 1] = render_serverlist_row(server)
			end
		end
	end

	local selected_server = find_selected_server()

	local selected_row_idx = 0
	if selected_server then
		for i, server in pairs(tabdata.lookup) do
			if selected_server.address == server.address and
					selected_server.port == server.port then
				selected_row_idx = i
				break
			end
		end
	end

	add("table[0.28,2.7;7.16,5.04;servers;" .. table.concat(rows, ",") ..
			";" .. selected_row_idx .. "]")
	if #rows == 0 then
		add(lp.label(1.0, 4.9, fgettext("No servers found."),
			{ w = 5.6, h = 0.7, align = "center", size = "*1.0", color = C.muted }))
	end

	----------------------------------------------------------------------------
	-- Right card: direct connect + selected server details
	----------------------------------------------------------------------------
	add(lp.bg(8.02, lp.CARD_Y, 4.66, lp.CARD_H, "card"))
	add(lp.label(8.3, 1.72, fgettext("Direct connect"),
		{ size = "*1.12", bold = true, color = C.title }))

	-- Address / port
	add(lp.field(8.28, 2.42, 2.98, "te_address", fgettext("Address"),
		core.settings:get("address") or "", false))
	add(lp.field(11.42, 2.42, 0.98, "te_port", fgettext("Port"),
		core.settings:get("remote_port") or "", false))

	-- Name / password (filled from the saved login when available)
	local saved_name = core.settings:get("name") or ""
	local saved_pwd = ""
	if lp_logins and core.settings:get_bool("lp_remember_passwords") then
		local e = lp_logins.get(core.settings:get("address") or "",
			tonumber(core.settings:get("remote_port")) or 30000)
		if e then
			saved_pwd = e.password or ""
			if (e.name or "") ~= "" then
				saved_name = e.name
			end
		end
	end
	add(lp.field(8.28, 3.32, 4.1, "te_name", fgettext("Name"), saved_name, false))
	add(lp.field(8.28, 4.22, 4.1, "te_pwd", fgettext("Password"), saved_pwd, true))

	-- Login / register
	local login_y = 5.0
	add(lp.btn_style("btn_mp_login", "primary"))
	if core.settings:get_bool("enable_split_login_register") then
		-- TRANSLATORS: Register an account on a server
		add(lp.btn_style("btn_mp_register", "ghost", ";font_size=*0.96"))
		add("button[" .. lp.rect(8.28, login_y, 1.98, 0.58) .. ";btn_mp_register;" ..
			fgettext("Register") .. "]")
		add("button[" .. lp.rect(10.4, login_y, 1.98, 0.58) .. ";btn_mp_login;" ..
			fgettext("Login") .. "]")
	else
		add("button[" .. lp.rect(8.28, login_y, 4.1, 0.58) .. ";btn_mp_login;" ..
			fgettext("Login") .. "]")
	end

	-- Selected server details heading + icon actions
	add(lp.line(8.28, 5.82, 4.1, C.line_soft))
	add(lp.micro(8.3, 5.94, fgettext("Description")))

	if selected_server then
		if selected_server.url then
			add(server_icon_button(10.64, 5.9, "lp_icon_globe.png", "btn_server_url",
				fgettext("Open server website")))
		else
			add("image[" .. lp.rect(10.69, 5.95, 0.3, 0.3) .. ";" ..
				lp.esc(t .. "lp_icon_web_off.png") .. "]")
		end

		local mods = selected_server.mods
		if mods and #mods > 0 then
			local tooltip = ""
			if selected_server.gameid then
				tooltip = fgettext("Game: $1", selected_server.gameid) .. "\n"
			end
			tooltip = tooltip .. fgettext("Number of mods: $1", #mods)
			add(server_icon_button(11.08, 5.9, "lp_icon_mods.png", "btn_view_mods", tooltip))
		else
			add("image[" .. lp.rect(11.13, 5.95, 0.3, 0.3) .. ";" ..
				lp.esc(t .. "lp_icon_mods_off.png") .. "]")
		end

		local clients_list = selected_server.clients_list
		local can_view_clients_list = clients_list and #clients_list > 0
		if can_view_clients_list then
			table.sort(clients_list, function(a, b)
				return a:lower() < b:lower()
			end)
			local max_clients = 5
			local tooltip
			if #clients_list > max_clients then
				tooltip = fgettext("Players:\n$1",
					table.concat(clients_list, "\n", 1, max_clients)) .. "\n..."
			else
				tooltip = fgettext("Players:\n$1", table.concat(clients_list, "\n"))
			end
			add(server_icon_button(11.52, 5.9, "lp_icon_players.png", "btn_view_clients", tooltip))
		else
			add("image[" .. lp.rect(11.57, 5.95, 0.3, 0.3) .. ";" ..
				lp.esc(t .. "lp_icon_players_off.png") .. "]")
		end

		if is_selected_fav() then
			add(server_icon_button(11.96, 5.9, "lp_icon_star.png",
				"btn_delete_favorite", fgettext("Remove favorite")))
		else
			add(server_icon_button(11.96, 5.9, "lp_icon_star_outline.png",
				"btn_add_favorite", fgettext("Add favorite")))
		end
	end

	add(lp.bg(8.28, 6.3, 4.14, 1.46, "dark"))
	if selected_server and selected_server.description then
		add("style_type[textarea;valign=top;font_size=*0.88;textcolor=#B8B8B8]")
		add("textarea[8.42,6.38;3.86,1.3;;;" ..
			lp.esc(selected_server.description) .. "]")
	else
		add(lp.label(8.42, 6.75, fgettext("Select a server to see its details."),
			{ w = 3.86, h = 0.6, align = "center", size = "*0.90", color = C.faint }))
	end

	return table.concat(fs)
end

--------------------------------------------------------------------------------

local function parse_search_input(input)
	if not input:find("%S") then
		return -- Return nil if nothing to search for
	end

	-- Search is not case sensitive
	input = input:lower()

	local query = {keywords = {}, mods = {}, players = {}}

	-- Process quotation enclosed parts
	input = input:gsub('(%S?)"([^"]*)"(%S?)', function(before, match, after)
		if before == "" and after == "" then -- Also have be separated by spaces
			table.insert(query.keywords, match)
			return " "
		end
		return before..'"'..match..'"'..after
	end)

	-- Separate by space characters and handle special prefixes
	-- (words with special prefixes need an exact match and none of them can contain spaces)
	for word in input:gmatch("%S+") do
		local mod = word:match("^mod:(.*)")
		table.insert(query.mods, mod)
		local player = word:match("^player:(.*)")
		table.insert(query.players, player)
		local game = word:match("^game:(.*)")
		query.game = query.game or game
		local sort = word:match("^sort:(.*)")
		query.sort = query.sort or sort
		if not (mod or player or game or sort) then
			table.insert(query.keywords, word)
		end
	end

	return query
end

-- Prepares the server to be used for searching
local function uncapitalize_server(server)
	local function table_lower(t)
		local r = {}
		for i, s in ipairs(t or {}) do
			r[i] = s:lower()
		end
		return r
	end

	return {
		name = (server.name or ""):lower(),
		description = (server.description or ""):lower(),
		gameid = (server.gameid or ""):lower(),
		mods = table_lower(server.mods),
		clients_list = table_lower(server.clients_list),
	}
end

-- Returns false if the query does not match
-- otherwise returns a number to adjust the sorting priority
local function matches_query(server, query)
	-- Search is not case sensitive
	server = uncapitalize_server(server)

	-- Check if mods found
	for _, mod in ipairs(query.mods) do
		if table.indexof(server.mods, mod) < 0 then
			return false
		end
	end

	-- Check if players found
	for _, player in ipairs(query.players) do
		if table.indexof(server.clients_list, player) < 0 then
			return false
		end
	end

	-- Check if game matches
	if query.game and query.game ~= server.gameid then
		return false
	end

	-- Check if keyword found
	local name_matches = true
	local description_matches = true
	for _, keyword in ipairs(query.keywords) do
		name_matches = name_matches and server.name:find(keyword, 1, true)
		description_matches = description_matches and server.description:find(keyword, 1, true)
	end

	return name_matches and 50 or description_matches and 0
end

-- Sorts the serverlist depending on the query
local function sort_servers(servers, query)
	local sort_by = query.sort or "relevance"

	local reverse = false
	if string.sub(sort_by, 1, 1) == "-" then
		reverse = true
		sort_by = string.sub(sort_by, 2)
	end

	local get_compare_val
	if sort_by == "mods" then
		get_compare_val = function(v)
			return v.mods and #v.mods or 0
		end
	elseif sort_by == "lag" then
		get_compare_val = function(v)
			return v.lag or math.huge
		end
	else
		local sort_indices = {
			players = "clients",
			uptime = "uptime",
			name = "name",
			ping = "ping",
			relevance = "points",
		}
		get_compare_val = function(v)
			return v[sort_indices[sort_by] or "points"]
		end
	end

	-- For those lower is typically better
	local asc = {
		name = true,
		ping = true,
		lag = true,
	}

	table.sort(servers, function(a, b)
		if reverse == (asc[sort_by] or false) then
			return get_compare_val(a) > get_compare_val(b)
		else
			return get_compare_val(a) < get_compare_val(b)
		end
	end)
end

local function search_server_list(input, tabdata)
	menudata.search_result = nil
	if #serverlistmgr.servers < 2 then
		return
	end


	tabdata.pre_search_selection = tabdata.pre_search_selection or find_selected_server()

	-- setup the search query
	local query = parse_search_input(input)
	if not query then
		return
	end

	menudata.search_result = {}

	-- Search the serverlist
	local search_result = {}
	for i, server in ipairs(serverlistmgr.servers) do
		local match = matches_query(server, query)
		if match then
			server.points = #serverlistmgr.servers - i + match
			table.insert(search_result, server)
		end
	end

	if #search_result == 0 then
		return
	end

	local current_server = find_selected_server()

	sort_servers(search_result, query)
	menudata.search_result = search_result

	-- Keep current selection if it's in search results
	if current_server then
	    for _, server in ipairs(search_result) do
			if server.address == current_server.address and
					server.port == current_server.port then
				return
			end
		end
	end

	-- Find first compatible server (favorite or public)
	for _, server in ipairs(search_result) do
		if is_server_protocol_compat(server.proto_min, server.proto_max) then
			set_selected_server(server)
			return
		end
	end
	-- If no compatible server found, clear selection
	set_selected_server(nil)
end

local function main_button_handler(tabview, fields, name, tabdata)
	if fields.te_name then
		gamedata.playername = fields.te_name
		core.settings:set("name", fields.te_name)
	end

	if fields.servers then
		local event = core.explode_table_event(fields.servers)
		local server = tabdata.lookup[event.row]

		if server then
			if event.type == "DCL" then
				if not is_server_protocol_compat_or_error(
						server.proto_min, server.proto_max) then
					return true
				end

				gamedata.mode       = "join"
				gamedata.address    = server.address
				gamedata.port       = server.port
				gamedata.playername = fields.te_name
				gamedata.selected_world = 0

				if fields.te_pwd then
					gamedata.password = fields.te_pwd
				end

				if gamedata.address and gamedata.port then
					set_selected_server(server)
					if lp_logins and core.settings:get_bool("lp_remember_passwords") then
						lp_logins.save(gamedata.address, gamedata.port,
							gamedata.playername, gamedata.password or "")
					end
					core.start()
				end
				return true
			end
			if event.type == "CHG" then
				set_selected_server(server)
				tabdata.pre_search_selection = nil
				return true
			end
		end
	end

	if fields.btn_add_favorite then
		serverlistmgr.add_favorite(find_selected_server())
		return true
	end

	if fields.btn_delete_favorite then
		local idx = core.get_table_index("servers")
		if not idx then return end

		serverlistmgr.delete_favorite(tabdata.lookup[idx])
		set_selected_server(tabdata.lookup[idx+1])
		return true
	end

	if fields.btn_server_url then
		core.open_url_dialog(find_selected_server().url)
		return true
	end

	if fields.btn_view_clients then
		local dlg = create_clientslist_dialog(find_selected_server())
		dlg:set_parent(tabview)
		tabview:hide()
		dlg:show()
		return true
	end

	if fields.btn_view_mods then
		local dlg = create_server_list_mods_dialog(find_selected_server())
		dlg:set_parent(tabview)
		tabview:hide()
		dlg:show()
		return true
	end

	if fields.btn_mp_clear then
		tabdata.search_for = ""
		menudata.search_result = nil
		if tabdata.pre_search_selection then
			set_selected_server(tabdata.pre_search_selection)
			tabdata.pre_search_selection = nil
		end
		return true
	end

	if fields.btn_mp_search or fields.key_enter_field == "te_search" then
		tabdata.search_for = fields.te_search
		search_server_list(fields.te_search, tabdata)
		return true
	end

	if fields.btn_mp_refresh then
		serverlistmgr.sync()
		return true
	end

	local host_filled = (fields.te_address ~= "") and fields.te_port:match("^%s*[1-9][0-9]*%s*$")
	local te_port_number = tonumber(fields.te_port)

	if (fields.btn_mp_login or fields.key_enter) and host_filled then
		gamedata.mode       = "join"
		gamedata.playername = fields.te_name
		gamedata.password   = fields.te_pwd
		gamedata.address    = fields.te_address
		gamedata.port       = te_port_number

		local enable_split_login_register = core.settings:get_bool("enable_split_login_register")
		gamedata.allow_login_or_register = enable_split_login_register and "login" or "any"
		gamedata.selected_world = 0

		local idx = core.get_table_index("servers")
		local server = idx and tabdata.lookup[idx]

		if server and server.address == gamedata.address and
				server.port == gamedata.port then

			serverlistmgr.add_favorite(server)

			if not is_server_protocol_compat_or_error(
					server.proto_min, server.proto_max) then
				return true
			end
		else
			serverlistmgr.add_favorite({
				address = gamedata.address,
				port = gamedata.port,
			})
		end

		core.settings:set("address",     gamedata.address)
		core.settings:set("remote_port", gamedata.port)

		if lp_logins and core.settings:get_bool("lp_remember_passwords") then
			lp_logins.save(gamedata.address, gamedata.port,
				gamedata.playername, gamedata.password or "")
		end
		core.start()
		return true
	end

	if fields.btn_mp_register and host_filled then
		local idx = core.get_table_index("servers")
		local server = idx and tabdata.lookup[idx]
		if server and (server.address ~= fields.te_address or server.port ~= te_port_number) then
			server = nil
		end

		if server and not is_server_protocol_compat_or_error(
					server.proto_min, server.proto_max) then
			return true
		end

		local dlg = create_register_dialog(fields.te_address, te_port_number, server)
		dlg:set_parent(tabview)
		tabview:hide()
		dlg:show()
		return true
	end

	return false
end

local function on_change(type)
	if type == "ENTER" then
		mm_game_theme.set_engine()
		serverlistmgr.sync()
	end
end

return {
	name = "online",
	caption = fgettext("Multiplayer"),
	cbf_formspec = get_formspec,
	cbf_button_handler = main_button_handler,
	on_change = on_change
}
