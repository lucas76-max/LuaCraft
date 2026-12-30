-- Luanti
-- Copyright (C) 2014 sapier
-- Copyright (C) 2018 rubenwardy <rw@rubenwardy.com>
-- SPDX-License-Identifier: LGPL-2.1-or-later


local function get_content_icons(packages_with_updates)
	local ret = {}
	for _, content in ipairs(packages_with_updates) do
		ret[content.virtual_path or content.path] = { type = "update" }
	end
	return ret
end


local SUBTAB_KEYS = { "games", "mods", "txps" }

local packages_raw, packages

local function update_packages()
	pkgmgr.load_all()

	packages_raw = {}
	table.insert_all(packages_raw, pkgmgr.games)
	table.insert_all(packages_raw, pkgmgr.texture_packs)
	table.insert_all(packages_raw, pkgmgr.global_mods:get_list())

	local function get_data()
		return packages_raw
	end

	local function is_equal(element, uid) --uid match
		return (element.type == "game" and element.id == uid) or
				element.name == uid
	end

	local category_types = { game = "games", txp = "txps", mod = "mods", modpack = "mods" }
	local function filter_by_category(element, category)
		return category_types[element.type] == category
	end

	packages = filterlist.create(get_data, pkgmgr.compare_package, is_equal, filter_by_category, {})
end

-- Enabled packs first ordered by priority, then disabled packs alphabetically
local function sort_resources_list(list)
	table.sort(list, function(a, b)
		if a.enabled ~= b.enabled then
			return a.enabled
		end
		if a.enabled then
			return a.order < b.order
		end
		return a.title:lower() < b.title:lower()
	end)
end

local function on_change(type)
	if type == "ENTER" then
		mm_game_theme.set_engine()
		update_packages()
	end
end

local function get_formspec(tabview, name, tabdata)
	if not packages then
		update_packages()
	end

	tabdata.selected_pkg = tabdata.selected_pkg or 1
	tabdata.subtab = tabdata.subtab or 1

	local lp = lp_theme
	local C = lp.C
	local t = defaulttexturedir
	local fs = {}
	local function add(s)
		fs[#fs + 1] = s
	end

	local subtab_key = SUBTAB_KEYS[tabdata.subtab]
	packages:set_filtercriteria(subtab_key)
	if subtab_key == "txps" then
		sort_resources_list(packages:get_list())
	end

	if tabdata.selected_path then
		for i, pkg in ipairs(packages:get_list()) do
			if pkg.path == tabdata.selected_path then
				tabdata.selected_pkg = i
				break
			end
		end
		tabdata.selected_path = nil
	end

	local use_technical_names = core.settings:get_bool("show_technical_names")

	local packages_with_updates = update_detector.get_all()
	local update_icons = get_content_icons(packages_with_updates)
	local update_count = #packages_with_updates
	local contentdb_label
	if update_count == 0 then
		contentdb_label = fgettext("Browse online content")
	else
		-- TRANSLATORS: $1 = number of available updates
		contentdb_label = fgettext("Browse online content [$1]", update_count)
	end

	add(lp.heading(fgettext("Content & Mods"),
		fgettext("Install games, mods and texture packs.")))

	----------------------------------------------------------------------------
	-- Left card: installed packages
	----------------------------------------------------------------------------
	add(lp.bg(0, lp.CARD_Y, 6.78, lp.CARD_H, "card"))

	-- Sub-tabs as monochrome pills
	local pills = {
		{ key = "games", label = fgettext("Games"), w = 1.5 },
		{ key = "mods", label = fgettext("Mods"), w = 1.3 },
		{ key = "txps", label = fgettext("Texture packs"), w = 2.3 },
	}
	local px = 0.28
	for i, p in ipairs(pills) do
		local bname = "content_subtab_" .. p.key
		add(lp.btn_style(bname, tabdata.subtab == i and "primary" or "ghost",
			";font_size=*0.84"))
		add("button[" .. lp.rect(px, 1.74, p.w, 0.54) .. ";" .. bname .. ";" ..
			lp.esc(p.label) .. "]")
		px = px + p.w + 0.1
	end

	add("style_type[table;font_size=*0.92]")
	add("tableoptions[background=#0D0D0D;border=false;highlight=#1F1F1F;" ..
		"highlight_text=#FFFFFF;color=#CFCFCF]")
	add("tablecolumns[color;tree;image,align=inline,width=1.15,tooltip=" ..
		fgettext("Update available?") ..
		",0=" .. lp.esc(t .. "blank.png") ..
		",4=" .. lp.esc(t .. "lp_icon_refresh.png") ..
			";text]")
	add("table[0.28,2.46;6.22,4.28;pkglist;" ..
		pkgmgr.render_packagelist(packages, use_technical_names, update_icons) ..
			";" .. tabdata.selected_pkg .. "]")

	if filterlist.size(packages) == 0 then
		add(lp.label(0.8, 4.3, fgettext("Nothing installed in this category yet."),
			{ w = 5.2, h = 0.7, align = "center", size = "*0.9", color = C.muted }))
	end

	if subtab_key == "txps" then
		local priority_tooltip = fgettext("Enabled texture packs are applied in priority order.") ..
			"\n" .. fgettext("If two packs provide the same texture, the one listed first wins.")
		add(lp.icon_button_style("btn_txp_info", 2))
		add("image_button[" .. lp.rect(6.12, 1.82, 0.38, 0.38) .. ";" ..
			lp.esc(t .. "lp_icon_info.png") .. ";btn_txp_info;]")
		add("tooltip[btn_txp_info;" .. lp.esc(priority_tooltip) .. "]")
	end

	add(lp.btn_style("btn_contentdb", "primary"))
	add("button[" .. lp.rect(0.28, 7.06, 6.22, 0.64) .. ";btn_contentdb;" ..
		lp.esc(contentdb_label) .. "]")

	----------------------------------------------------------------------------
	-- Right card: package details
	----------------------------------------------------------------------------
	add(lp.bg(7.2, lp.CARD_Y, 5.48, lp.CARD_H, "card"))

	local selected_pkg
	if filterlist.size(packages) >= tabdata.selected_pkg then
		selected_pkg = packages:get_list()[tabdata.selected_pkg]
	end

	if selected_pkg then
		local valid_screenshots = {
			-- See also contentdb/app/tasks/importtasks.py, def import_repo_screenshot
			selected_pkg.path .. DIR_DELIM .. "screenshot.png",
			selected_pkg.path .. DIR_DELIM .. "screenshot.jpg",
			selected_pkg.path .. DIR_DELIM .. "screenshot.jpeg",
		}

		-- Check for screenshot being available
		local modscreenshot
		for _, screenshotfilename in ipairs(valid_screenshots) do
			local screenshotfile, err = io.open(screenshotfilename, "r")
			if not err then
				screenshotfile:close()
				modscreenshot = screenshotfilename
				break
			end
		end

		-- Fallback to no_screenshot if no screenshot is avaliable
		if not modscreenshot then
			modscreenshot = t .. "lp_no_screenshot.png"
		end

		local desc = fgettext("No package description available")
		if selected_pkg.description and selected_pkg.description:trim() ~= "" then
			desc = selected_pkg.description
		end

		local info = core.get_content_info(selected_pkg.path)

		local title_and_name = selected_pkg.title or selected_pkg.name
		if selected_pkg.type ~= "game" then
			title_and_name = title_and_name .. "\n" .. selected_pkg.name
		end

		-- For modpacks the Rename button is added with the other actions below.
		if not selected_pkg.is_modpack and selected_pkg.type == "mod" then
			-- Show dependencies for mods
			desc = desc .. "\n\n"
			local toadd_hard = table.concat(info.depends or {}, "\n")
			local toadd_soft = table.concat(info.optional_depends or {}, "\n")
			if toadd_hard == "" and toadd_soft == "" then
				desc = desc .. fgettext("No dependencies.")
			else
				if toadd_hard ~= "" then
					desc = desc .. fgettext("Dependencies:") ..
						"\n" .. toadd_hard
				end
				if toadd_soft ~= "" then
					if toadd_hard ~= "" then
						desc = desc .. "\n\n"
					end
					desc = desc .. fgettext("Optional dependencies:") ..
						"\n" .. toadd_soft
				end
						end
		end

		-- Screenshot and title
		add("image[" .. lp.rect(7.46, 1.82, 2.7, 1.8) .. ";" .. lp.esc(modscreenshot) .. "]")
		add("style_type[textarea;valign=top;font=bold;font_size=*1.02;textcolor=#FFFFFF]")
		add("textarea[10.34,1.84;2.08,1.78;;;" .. lp.esc(title_and_name) .. "]")

		-- Description card
		add(lp.bg(7.46, 3.88, 4.96, 2.08, "dark"))
		add("style_type[textarea;valign=top;font=normal;font_size=*0.88;textcolor=#B8B8B8]")
		add("textarea[7.6,3.96;4.68,1.92;;;" .. lp.esc(desc) .. "]")

		-- Install management buttons: every action shares one row, no overlap.
		local actions = {}
		local function add_action(name, label, kind)
			actions[#actions + 1] = { name = name, label = label, kind = kind }
		end

		if selected_pkg.is_modpack then
			add_action("btn_mod_mgr_rename_modpack", fgettext("Rename"), "ghost")
		elseif selected_pkg.type == "txp" then
			if selected_pkg.enabled then
				add_action("btn_mod_mgr_disable_txp", fgettext("Disable Texture Pack"), "ghost")
				local enabled_count = #pkgmgr.get_enabled_texture_packs()
				if selected_pkg.order > 1 then
					add_action("btn_mod_mgr_txp_move_up", fgettext("Move Up"), "ghost")
				end
				if selected_pkg.order < enabled_count then
					add_action("btn_mod_mgr_txp_move_down", fgettext("Move Down"), "ghost")
				end
			else
				add_action("btn_mod_mgr_use_txp", fgettext("Enable Texture Pack"), "ghost")
			end
		end

		if core.may_modify_path(selected_pkg.path) then
			add_action("btn_mod_mgr_delete_mod", fgettext("Uninstall"), "danger")
		end

		if update_icons[selected_pkg.virtual_path or selected_pkg.path] then
			add_action("btn_mod_mgr_update", fgettext("Update"), "primary")
		end

		if #actions > 0 then
			local action_y = 7.06
			local ax, aw, gap = 7.46, 4.96, 0.1
			local function is_wide(name)
				return name == "btn_mod_mgr_disable_txp" or
					name == "btn_mod_mgr_rename_modpack" or
					name == "btn_mod_mgr_use_txp"
			end
			local n_wide, n_small = 0, 0
			for _, act in ipairs(actions) do
				if is_wide(act.name) then
					n_wide = n_wide + 1
				else
					n_small = n_small + 1
				end
			end
			local small_w = 1.3
			local wide_w = 0
			if n_wide > 0 then
				wide_w = (aw - (n_small + n_wide - 1) * gap - n_small * small_w) / n_wide
			elseif n_small > 0 then
				small_w = (aw - (n_small - 1) * gap) / n_small
			end
			local x = ax
			for _, act in ipairs(actions) do
				local w = is_wide(act.name) and wide_w or small_w
				local extras = ""
				if w < 1.45 then
					extras = ";font_size=*0.80"
				elseif w < 2.6 then
					extras = ";font_size=*0.84"
				end
				add(lp.btn_style(act.name, act.kind, extras))
				add("button[" .. lp.rect(x, action_y, w, 0.62) .. ";" ..
					act.name .. ";" .. act.label .. "]")
				x = x + w + gap
			end
		end
	else
		add(lp.label(7.46, 4.1, fgettext("Select a package to see its details."),
			{ w = 4.96, h = 0.8, align = "center", size = "*0.9", color = C.muted }))
	end

	return table.concat(fs)
end

local function handle_doubleclick(pkg, tabdata)
	if pkg.type == "txp" then
		pkgmgr.set_texture_pack_enabled(pkg.path, not pkg.enabled)
		tabdata.selected_path = pkg.path
		packages = nil
		pkgmgr.reload_texture_packs()

		mm_game_theme.init()
		mm_game_theme.set_engine()
	end
end

local function handle_buttons(tabview, fields, tabname, tabdata)

	if fields.content_subtab_games then
		tabdata.subtab = 1
		tabdata.selected_pkg = 1
		return true
	end

	if fields.content_subtab_mods then
		tabdata.subtab = 2
		tabdata.selected_pkg = 1
		return true
	end

	if fields.content_subtab_txps then
		tabdata.subtab = 3
		tabdata.selected_pkg = 1
		return true
	end

	if fields.content_subtab then
		tabdata.subtab = tonumber(fields.content_subtab)
		tabdata.selected_pkg = 1
		return true
	end

	if fields.pkglist then
		local event = core.explode_table_event(fields.pkglist)
		tabdata.selected_pkg = event.row
		if event.type == "DCL" then
			handle_doubleclick(packages:get_list()[tabdata.selected_pkg], tabdata)
		end
		return true
	end

	if fields.btn_contentdb then
		local dlg = create_contentdb_dlg()
		dlg:set_parent(tabview)
		tabview:hide()
		dlg:show()
		packages = nil
		return true
	end

	if fields.btn_mod_mgr_rename_modpack then
		local mod = packages:get_list()[tabdata.selected_pkg]
		local dlg_renamemp = create_rename_modpack_dlg(mod)
		dlg_renamemp:set_parent(tabview)
		tabview:hide()
		dlg_renamemp:show()
		packages = nil
		return true
	end

	if fields.btn_mod_mgr_delete_mod then
		local mod = packages:get_list()[tabdata.selected_pkg]
		local dlg_delmod = create_delete_content_dlg(mod)
		dlg_delmod:set_parent(tabview)
		tabview:hide()
		dlg_delmod:show()
		packages = nil
		return true
	end

	if fields.btn_mod_mgr_update then
		local pkg = packages:get_list()[tabdata.selected_pkg]
		local dlg = create_contentdb_dlg(nil, pkgmgr.get_contentdb_id(pkg))
		dlg:set_parent(tabview)
		tabview:hide()
		dlg:show()
		packages = nil
		return true
	end

	if fields.btn_mod_mgr_use_txp or fields.btn_mod_mgr_disable_txp then
		local pkg = packages:get_list()[tabdata.selected_pkg]
		pkgmgr.set_texture_pack_enabled(pkg.path, fields.btn_mod_mgr_use_txp ~= nil)
		tabdata.selected_path = pkg.path
		packages = nil
		pkgmgr.reload_texture_packs()

		mm_game_theme.init()
		mm_game_theme.set_engine()
		return true
	end

	if fields.btn_mod_mgr_txp_move_up or fields.btn_mod_mgr_txp_move_down then
		local pkg = packages:get_list()[tabdata.selected_pkg]
		local delta = fields.btn_mod_mgr_txp_move_up and -1 or 1
		pkgmgr.move_texture_pack(pkg.path, delta)
		tabdata.selected_path = pkg.path
		packages = nil
		pkgmgr.reload_texture_packs()
		return true
	end

	return false
end

return {
	name = "content",
	caption = function()
		local update_count = core.settings:get_bool("contentdb_enable_updates_indicator") and update_detector.get_count() or 0
		if update_count == 0 then
			return fgettext("Content & Mods")
		else
			-- TRANSLATORS: $1 = number of available updates
			return fgettext("Content & Mods [$1]", update_count)
		end
	end,
	cbf_formspec = get_formspec,
	cbf_button_handler = handle_buttons,
	on_change = on_change
}
