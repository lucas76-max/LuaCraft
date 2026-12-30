-- Luanti
-- Copyright (C) 2013 sapier
-- SPDX-License-Identifier: LGPL-2.1-or-later


local function prepare_credits(dest, source)
	local string = table.concat(source, "\n") .. "\n"

	string = core.hypertext_escape(string)
	string = string:gsub("%[.-%]", "<gray>%1</gray>")

	table.insert(dest, string)
end

local function get_credits()
	local f = assert(io.open(core.get_mainmenu_path() .. "/credits.json"))
	local json = core.parse_json(f:read("*all"))
	f:close()
	return json
end

local function get_renderer_info()
	local ret = {}

	-- OpenGL version, stripped to just the important part
	local s1 = core.get_active_renderer()
	if s1:sub(1, 7) == "OpenGL " then
		s1 = s1:sub(8)
	end
	local m = s1:match("^[%d.]+")
	if not m then
		m = s1:match("^ES [%d.]+")
	end
	ret[#ret+1] = m or s1
	-- video driver
	ret[#ret+1] = core.get_active_driver():lower()
	-- irrlicht device
	ret[#ret+1] = core.get_active_irrlicht_device():upper()

	return table.concat(ret, " / ")
end

return {
	name = "about",
	caption = fgettext("About & Credits"),

	cbf_formspec = function(tabview, name, tabdata)
		local lp = lp_theme
		local C = lp.C
		local version = core.get_version()
		local version_text = (version.project or "Luanti") .. " " .. (version.string or "")
		local fs = {}
		local function add(s)
			fs[#fs + 1] = s
		end

		add(lp.heading(fgettext("About & Credits"),
			fgettext("Android client based on Luanti $1", version.string or "")))

		----------------------------------------------------------------------------
		-- Left card: application info
		----------------------------------------------------------------------------
		add(lp.bg(0, lp.CARD_Y, 4.4, lp.CARD_H, "card"))
		add("image[" .. lp.rect(1.45, 1.84, 1.5, 1.5) .. ";" .. lp.tex("lp_logo.png") .. "]")
		add(lp.label(0.5, 3.5, "LuaCraft",
			{ w = 3.4, h = 0.6, align = "center", size = "*1.65", bold = true, color = C.title }))
		add(lp.label(0.5, 4.1, version_text,
			{ w = 3.4, h = 0.4, align = "center", size = "*0.84", color = C.muted }))

		add("style_type[button_url;border=false;textcolor=#FFFFFF]")
		add("button_url[1.0,4.72;2.4,0.52;homepage;luanti.org;https://www.luanti.org/]")

		if PLATFORM == "Android" then
			add(lp.btn_style("share_debug", "ghost"))
			add("button[" .. lp.rect(0.85, 5.42, 2.7, 0.62) .. ";share_debug;" ..
				fgettext("Share debug log") .. "]")
		else
			add(lp.btn_style("userdata", "ghost", ";font_size=*0.8"))
			add("tooltip[userdata;" .. lp.esc(
				fgettext("Opens the directory that contains user-provided worlds, games, mods,\n" ..
						"and texture packs in a file manager / explorer.")) .. "]")
			add("button[" .. lp.rect(0.6, 5.42, 3.2, 0.62) .. ";userdata;" ..
				fgettext("Open User Data Directory") .. "]")
		end

		add("style_type[textarea;valign=center;halign=center;font=normal;" ..
			"font_size=*0.72;textcolor=#7A7A7A]")
		local active_renderer_info = fgettext("Active renderer:") .. "\n" ..
			get_renderer_info()
		add("textarea[0.5,6.34;3.4,0.95;;;" .. lp.esc(active_renderer_info) .. "]")

		----------------------------------------------------------------------------
		-- Right card: credits
		----------------------------------------------------------------------------
		add(lp.bg(5.06, lp.CARD_Y, 7.62, lp.CARD_H, "card"))
		add(lp.label(5.34, 1.74, fgettext("Credits"),
			{ size = "*1.12", bold = true, color = C.title }))

		local hypertext = {
			"<tag name=heading color=#FFFFFF>",
			"<tag name=gray color=#8A8A8A>",
		}

		local credits = get_credits()

		-- Background screenshots: source and license of each picture.
		table.insert_all(hypertext, {
			"<heading><b>", fgettext_ne("Background screenshots"), "</b></heading>\n",
		})
		-- All 65 screenshots (12 bundled + 53 remote links), from the same
		-- JSON list as the C++ LPShots manager; fall back to the 12 bundled.
		local shot_list = lp_theme.backgrounds
		local f = io.open(defaulttexturedir .. "luantiplus_shots.json", "r")
		if f then
			local content = f:read("*a")
			f:close()
			local ok, data = pcall(core.parse_json, content)
			if ok and type(data) == "table" and #data > 0 then
				shot_list = data
			end
		end
		for _, bg in ipairs(shot_list) do
			local source = bg.source
			if not source or source == "" then
				source = "Wikimedia Commons"
			end
			local line = "<b>" .. core.hypertext_escape(bg.title) .. "</b>\n" ..
				core.hypertext_escape(bg.author) .. " - " ..
				core.hypertext_escape(bg.license) .. " - " ..
				"<a href=\"" .. core.hypertext_escape(bg.url) .. "\">" ..
				core.hypertext_escape(source) .. "</a>\n"
			table.insert(hypertext, line)
		end
		table.insert_all(hypertext, {
			"<gray>", fgettext_ne("12 of the 65 screenshots are bundled in the " ..
				"app; the other 53 are downloaded on demand from Wikimedia " ..
				"Commons and kept in a temporary cache (10 files max). " ..
				"Their credit is shown on screen while the image is displayed."),
			"\n</gray>\n",
		})

		table.insert_all(hypertext, {
			"<heading><b>", fgettext_ne("Core Developers"), "</b></heading>\n",
		})
		prepare_credits(hypertext, credits.core_developers)
		table.insert_all(hypertext, {
			"\n",
			"<heading><b>", fgettext_ne("Core Team"), "</b></heading>\n",
		})
		prepare_credits(hypertext, credits.core_team)
		table.insert_all(hypertext, {
			"\n",
			"<heading><b>", fgettext_ne("Active Contributors"), "</b></heading>\n",
		})
		prepare_credits(hypertext, credits.contributors)
		table.insert_all(hypertext, {
			"\n",
			"<heading><b>", fgettext_ne("Previous Core Developers"), "</b></heading>\n",
		})
		prepare_credits(hypertext, credits.previous_core_developers)
		table.insert_all(hypertext, {
			"\n",
			"<heading><b>", fgettext_ne("Previous Contributors"), "</b></heading>\n",
		})
		prepare_credits(hypertext, credits.previous_contributors)

		hypertext = table.concat(hypertext):sub(1, -2)

		add("hypertext[5.34,2.2;7.06,5.5;credits;" .. lp.esc(hypertext) .. "]")

		return table.concat(fs)
	end,

	cbf_button_handler = function(this, fields, name, tabdata)
		if fields.share_debug then
			local path = core.get_user_path() .. DIR_DELIM .. "debug.txt"
			core.share_file(path)
		end

		if fields.userdata then
			core.open_dir(core.get_user_path())
		end
	end,

	on_change = function(type)
		if type == "ENTER" then
			mm_game_theme.set_engine()
		end
	end,
}
