-- Luanti
-- Copyright (C) 2014 sapier
-- SPDX-License-Identifier: LGPL-2.1-or-later


local current_game, singleplayer_refresh_gamebar
local valid_disabled_settings = {
	["enable_damage"]=true,
	["creative_mode"]=true,
	["enable_server"]=true,
}

-- Name and port stored to persist when updating the formspec
local current_name = core.settings:get("name")
local current_port = core.settings:get("port")

-- Currently chosen game in gamebar for theming and filtering
function current_game()
	local gameid = core.settings:get("menu_last_game")
	local game = gameid and pkgmgr.find_by_gameid(gameid)
	-- Fall back to first game installed if one exists.
	if not game and #pkgmgr.games > 0 then

		-- If devtest is the first game in the list and there is another
		-- game available, pick the other game instead.
		local picked_game
		if pkgmgr.games[1].id == "devtest" and #pkgmgr.games > 1 then
			picked_game = 2
		else
			picked_game = 1
		end

		game = pkgmgr.games[picked_game]
		gameid = game.id
		core.settings:set("menu_last_game", gameid)
	end

	return game
end

-- Apply menu changes from given game
function apply_game(game)
	core.settings:set("menu_last_game", game.id)
	menudata.worldlist:set_filtercriteria(game.id)

	mm_game_theme.set_game(game)

	local index = filterlist.get_current_index(menudata.worldlist,
		tonumber(core.settings:get("mainmenu_last_selected_world")))
	if not index or index < 1 then
		local selected = core.get_textlist_index("sp_worlds")
		if selected ~= nil and selected < #menudata.worldlist:get_list() then
			index = selected
		else
			index = #menudata.worldlist:get_list()
		end
	end
	menu_worldmt_legacy(index)
end

function singleplayer_refresh_gamebar()

	local old_bar = ui.find_by_name("game_button_bar")
	if old_bar ~= nil then
		old_bar:delete()
	end

	-- Hide gamebar if no games are installed
	if #pkgmgr.games == 0 then
		return false
	end

	local function game_buttonbar_button_handler(fields)
		for _, game in ipairs(pkgmgr.games) do
			if fields["game_btnbar_" .. game.id] then
				apply_game(game)
				return true
			end
		end
	end

	local gamebar_pos_x = MAIN_TAB_X
	local gamebar_pos_y = MAIN_TAB_Y + MAIN_TAB_H + GAMEBAR_OFFSET_DESKTOP

	local btnbar = buttonbar_create(
			"game_button_bar",
			{x = gamebar_pos_x, y = gamebar_pos_y},
			{x = MAIN_TAB_W, y = GAMEBAR_H},
			"#050505",
			game_buttonbar_button_handler)

	for _, game in ipairs(pkgmgr.games) do
		local btn_name = "game_btnbar_" .. game.id
		local text = game.title or game.id
		local tooltip = core.formspec_escape(game.title or game.id)
		btnbar:add_button(btn_name, core.formspec_escape(text), "", tooltip)
	end

	btnbar:add_button("game_open_cdb", "+", "", fgettext("Install games from ContentDB"))
	return true
end

local function get_disabled_settings(game)
	if not game then
		return {}
	end

	local gameconfig = Settings(game.path .. "/game.conf")
	local disabled_settings = {}
	if gameconfig then
		local disabled_settings_str = (gameconfig:get("disabled_settings") or ""):split()
		for _, value in pairs(disabled_settings_str) do
			local state = false
			value = value:trim()
			if string.sub(value, 1, 1) == "!" then
				state = true
				value = string.sub(value, 2)
			end
			if valid_disabled_settings[value] then
				disabled_settings[value] = state
			else
				core.log("error", "Invalid disabled setting in game.conf: "..tostring(value))
			end
		end
	end
	return disabled_settings
end

local function get_formspec(tabview, name, tabdata)
	local lp = lp_theme
	local C = lp.C
	local fs = {}
	local function add(s)
		fs[#fs + 1] = s
	end

	add(lp.heading(fgettext("Solo & Hosting"),
		fgettext("Pick a world, adjust options and start or host a game.")))

	-- Point the player to ContentDB when no games are found
	if #pkgmgr.games == 0 then
		local hypertext = "<global valign=middle halign=center size=18>" ..
				fgettext_ne("Luanti is a game-creation platform that allows you to play many different games.") .. "\n" ..
				fgettext_ne("Luanti doesn't come with a game by default.") .. " " ..
				fgettext_ne("You need to install a game before you can create a world.")

		add(lp.bg(0, lp.CARD_Y, 12.68, lp.CARD_H, "card"))
		add("hypertext[0.6,2.3;11.48,2.2;ht;" .. lp.esc(hypertext) .. "]")
		add(lp.btn_style("game_open_cdb", "primary"))
		add("button[" .. lp.rect(3.97, 4.9, 4.74, 0.72) .. ";game_open_cdb;" ..
			fgettext("Install a game") .. "]")
		return table.concat(fs)
	end

	local index = core.get_textlist_index("sp_worlds") or filterlist.get_current_index(menudata.worldlist,
			tonumber(core.settings:get("mainmenu_last_selected_world"))) or 0

	local list = menudata.worldlist:get_list()
	-- When changing tabs to a world list with fewer entries, the last index is selected (visually).
	-- However, the formspec fields lag behind, thus 'index > #list' can be a valid choice.
	local world = list and list[math.min(index, #list)]
	local game

	if world then
		game = pkgmgr.find_by_gameid(world.gameid)
	else
		game = current_game()
	end
	local disabled_settings = get_disabled_settings(game)

	----------------------------------------------------------------------------
	-- Left card: worlds list
	----------------------------------------------------------------------------
	add(lp.bg(0, lp.CARD_Y, 7.28, lp.CARD_H, "card"))
	add(lp.micro(0.3, 1.74, fgettext("Select World:")))

	add("style_type[textlist;font_size=*0.95]")
	add("textlist[0.28,2.02;6.72,4.78;sp_worlds;" .. menu_render_worldlist() ..
			";" .. index .. "]")

	if not world then
		add(lp.label(0.6, 4.12,
			fgettext("No worlds yet. Create a new world to start playing."),
			{ w = 6.1, h = 0.8, align = "center", size = "*0.9", color = C.muted }))
	end

	-- World actions
	local act_y = 7.04
	if world then
		add(lp.btn_style("world_delete", "danger"))
		add("button[" .. lp.rect(0.28, act_y, 1.72, 0.62) .. ";world_delete;" ..
			fgettext("Delete") .. "]")
		add(lp.btn_style("world_configure", "ghost"))
		add("button[" .. lp.rect(2.12, act_y, 2.5, 0.62) .. ";world_configure;" ..
			fgettext("Select Mods") .. "]")
		add(lp.btn_style("world_create", "ghost"))
		add("button[" .. lp.rect(4.74, act_y, 2.26, 0.62) .. ";world_create;" ..
			fgettext("New") .. "]")
	else
		add(lp.btn_style("world_create", "primary"))
		add("button[" .. lp.rect(0.28, act_y, 6.72, 0.62) .. ";world_create;" ..
			fgettext("New") .. "]")
	end

	----------------------------------------------------------------------------
	-- Right card: options and play button
	----------------------------------------------------------------------------
	add(lp.bg(7.66, lp.CARD_Y, 5.02, lp.CARD_H, "card"))
	add(lp.label(7.94, 1.72, fgettext("World Options"),
		{ size = "*1.12", bold = true, color = C.title }))

	if world then
		local y = 2.16
		local ystep = 0.46

		if disabled_settings["creative_mode"] == nil then
			add("checkbox[7.96," .. y .. ";cb_creative_mode;" .. fgettext("Creative Mode") .. ";" ..
				dump(core.settings:get_bool("creative_mode")) .. "]")
			y = y + ystep
		end
		if disabled_settings["enable_damage"] == nil then
			add("checkbox[7.96," .. y .. ";cb_enable_damage;" .. fgettext("Enable Damage") .. ";" ..
				dump(core.settings:get_bool("enable_damage")) .. "]")
			y = y + ystep
		end
		local host_allowed = disabled_settings["enable_server"] == nil
		if host_allowed then
			add("checkbox[7.96," .. y .. ";cb_server;" .. fgettext("Host Server") .. ";" ..
				dump(core.settings:get_bool("enable_server")) .. "]")
			y = y + ystep
		end

		local host = host_allowed and core.settings:get_bool("enable_server")
		if host then
			add(lp.field(7.94, 3.96, 4.46, "te_playername", fgettext("Name"),
				current_name or "", false))
			add(lp.field(7.94, 4.86, 4.46, "te_passwd", fgettext("Password"), "", true))

			local bind_addr = core.settings:get("bind_address")
			if bind_addr ~= nil and bind_addr ~= "" then
				add(lp.field(7.94, 5.76, 2.62, "te_serveraddr", fgettext("Bind Address"),
					bind_addr, false))
				add(lp.field(10.70, 5.76, 1.7, "te_serverport", fgettext("Port"),
					current_port or "", false))
			else
				add(lp.field(7.94, 5.76, 4.46, "te_serverport", fgettext("Server Port"),
					current_port or "", false))
			end

			add("checkbox[7.96,6.6;cb_server_announce;" .. fgettext("Announce Server") .. ";" ..
				dump(core.settings:get_bool("server_announce")) .. "]")
		end

		local play_label = host and fgettext("Host Game") or fgettext("Play Game")
		add(lp.btn_style("play", "primary"))
		add("button[" .. lp.rect(7.94, 7.06, 4.46, 0.62) .. ";play;" .. play_label .. "]")
	else
		add(lp.label(7.94, 4.25,
			fgettext("Create a new world to start playing."),
			{ w = 4.46, h = 0.9, align = "center", size = "*0.9", color = C.muted }))
	end

	return table.concat(fs)
end

local function main_button_handler(this, fields, name, tabdata)

	assert(name == "local")

	if fields.game_open_cdb then
		local maintab = ui.find_by_name("maintab")
		local dlg = create_contentdb_dlg("game")
		dlg:set_parent(maintab)
		maintab:hide()
		dlg:show()
		return true
	end

	if this.dlg_create_world_closed_at == nil then
		this.dlg_create_world_closed_at = 0
	end

	local world_doubleclick = false

	if fields["te_playername"] then
		current_name = fields["te_playername"]
	end

	if fields["te_serverport"] then
		current_port = fields["te_serverport"]
	end

	if fields["sp_worlds"] ~= nil then
		local event = core.explode_textlist_event(fields["sp_worlds"])
		local selected = core.get_textlist_index("sp_worlds")

		menu_worldmt_legacy(selected)

		if event.type == "DCL" then
			world_doubleclick = true
		end

		if event.type == "CHG" and selected ~= nil then
			core.settings:set("mainmenu_last_selected_world",
				menudata.worldlist:get_raw_index(selected))
			return true
		end
	end

	if menu_handle_key_up_down(fields,"sp_worlds","mainmenu_last_selected_world") then
		return true
	end

	if fields["cb_creative_mode"] then
		core.settings:set("creative_mode", fields["cb_creative_mode"])
		local selected = core.get_textlist_index("sp_worlds")
		menu_worldmt(selected, "creative_mode", fields["cb_creative_mode"])

		return true
	end

	if fields["cb_enable_damage"] then
		core.settings:set("enable_damage", fields["cb_enable_damage"])
		local selected = core.get_textlist_index("sp_worlds")
		menu_worldmt(selected, "enable_damage", fields["cb_enable_damage"])

		return true
	end

	if fields["cb_server"] then
		core.settings:set("enable_server", fields["cb_server"])

		return true
	end

	if fields["cb_server_announce"] then
		core.settings:set("server_announce", fields["cb_server_announce"])
		local selected = core.get_textlist_index("srv_worlds")
		menu_worldmt(selected, "server_announce", fields["cb_server_announce"])

		return true
	end

	if fields["play"] ~= nil or world_doubleclick or fields["key_enter"] then
		local enter_key_duration = core.get_us_time() - this.dlg_create_world_closed_at
		if world_doubleclick and enter_key_duration <= 200000 then -- 200 ms
			this.dlg_create_world_closed_at = 0
			return true
		end

		local selected = core.get_textlist_index("sp_worlds")
		gamedata.selected_world = menudata.worldlist:get_raw_index(selected)

		if selected == nil or gamedata.selected_world == 0 then
			return true
		end

		-- Update last game
		local world = menudata.worldlist:get_raw_element(gamedata.selected_world)
		local game_obj
		if world then
			game_obj = pkgmgr.find_by_gameid(world.gameid)
			core.settings:set("menu_last_game", game_obj.id)
		end

		local disabled_settings = get_disabled_settings(game_obj)
		for k, _ in pairs(valid_disabled_settings) do
			local v = disabled_settings[k]
			if v ~= nil then
				if k == "enable_server" and v == true then
					error("Setting 'enable_server' cannot be force-enabled! The game.conf needs to be fixed.")
				end
				core.settings:set_bool(k, disabled_settings[k])
			end
		end

		if core.settings:get_bool("enable_server") then
			gamedata.mode       = "host"
			gamedata.playername = fields["te_playername"]
			gamedata.password   = fields["te_passwd"]
			gamedata.port       = fields["te_serverport"]
			gamedata.address    = ""

			core.settings:set("port",gamedata.port)
			if fields["te_serveraddr"] ~= nil then
				core.settings:set("bind_address",fields["te_serveraddr"])
			end
		else
			gamedata.mode = "singleplayer"
		end

		core.start()
		return true
	end

	if fields["world_create"] ~= nil then
		this.dlg_create_world_closed_at = 0
		local create_world_dlg = create_create_world_dlg()
		create_world_dlg:set_parent(this)
		this:hide()
		create_world_dlg:show()
		return true
	end

	if fields["world_delete"] ~= nil then
		local selected = core.get_textlist_index("sp_worlds")
		if selected ~= nil and
			selected <= menudata.worldlist:size() then
			local world = menudata.worldlist:get_list()[selected]
			if world ~= nil and
				world.name ~= nil and
				world.name ~= "" then
				local index = menudata.worldlist:get_raw_index(selected)
				local delete_world_dlg = create_delete_world_dlg(world.name,index)
				delete_world_dlg:set_parent(this)
				this:hide()
				delete_world_dlg:show()
			end
		end

		return true
	end

	if fields["world_configure"] ~= nil then
		local selected = core.get_textlist_index("sp_worlds")
		if selected ~= nil then
			local configdialog =
				create_configure_world_dlg(
						menudata.worldlist:get_raw_index(selected))

			if (configdialog ~= nil) then
				configdialog:set_parent(this)
				this:hide()
				configdialog:show()
			end
		end

		return true
	end
end

local function on_change(type)
	if type == "ENTER" then
		local game = current_game()
		if game then
			apply_game(game)
		else
			mm_game_theme.set_engine()
		end

		if singleplayer_refresh_gamebar() then
			ui.find_by_name("game_button_bar"):show()
		end
	elseif type == "LEAVE" then
		menudata.worldlist:set_filtercriteria(nil)
		local gamebar = ui.find_by_name("game_button_bar")
		if gamebar then
			gamebar:hide()
		end
	end
end

--------------------------------------------------------------------------------
return {
	name = "local",
	caption = fgettext("Solo & Hosting"),
	cbf_formspec = get_formspec,
	cbf_button_handler = main_button_handler,
	on_change = on_change
}
