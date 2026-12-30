-- Luanti
-- Copyright (C) 2013 sapier
-- SPDX-License-Identifier: LGPL-2.1-or-later


local function prepare_credits(dest, source)
	dest[#dest + 1] = table.concat(source, "\n") .. "\n"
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
	local s1 = core.get_active_renderer and core.get_active_renderer() or "?"
	if s1:sub(1, 7) == "OpenGL " then
		s1 = s1:sub(8)
	end
	local m = s1:match("^[%d.]+")
	if not m then
		m = s1:match("^ES [%d.]+")
	end
	ret[#ret+1] = m or s1
	-- video driver
	if core.get_active_driver then
		ret[#ret+1] = core.get_active_driver():lower()
	end
	-- irrlicht device
	if core.get_active_irrlicht_device then
		ret[#ret+1] = core.get_active_irrlicht_device():upper()
	end

	return table.concat(ret, " / ")
end

return {
	name = "about",
	caption = fgettext("About & Credits"),

	cbf_formspec = function(tabview, name, tabdata)
		local lp = lp_theme
		local version = core.get_version()
		local version_text = (version.project or "Luanti") .. " " .. (version.string or "")
		local fs = {}
		local function add(s)
			fs[#fs + 1] = s
		end

		add(lp.label(0, 0.12, fgettext("About & Credits")))
		add(lp.label(0.02, 0.82,
			fgettext("Android client based on Luanti $1", version.string or "")))

		----------------------------------------------------------------------------
		-- Left: application info
		----------------------------------------------------------------------------
		add(lp.label(0.4, 1.9, "LuaCraft"))
		add(lp.label(0.4, 2.4, version_text))

		add("button[0.4,3.0;2.6,0.6;homepage;luanti.org]")

		if PLATFORM == "Android" then
			add("button[0.4,3.8;3.2,0.6;share_debug;" ..
				fgettext("Share debug log") .. "]")
		else
			add("button[0.4,3.8;3.2,0.6;userdata;" ..
				fgettext("Open User Data Directory") .. "]")
		end

		local active_renderer_info = fgettext("Active renderer:") .. "\n" ..
			get_renderer_info()
		add("textarea[0.4,4.7;3.6,1.2;;;" .. lp.esc(active_renderer_info) .. "]")

		----------------------------------------------------------------------------
		-- Right: credits
		----------------------------------------------------------------------------
		add(lp.label(5.0, 1.72, fgettext("Credits")))

		local credits_text = {}
		local credits = get_credits()

		-- Background screenshots: source and license of each picture.
		credits_text[#credits_text + 1] = fgettext("Background screenshots") .. "\n"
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
			credits_text[#credits_text + 1] = bg.title .. "\n" ..
				bg.author .. " - " .. bg.license .. " - " .. source .. " - " .. bg.url .. "\n"
		end
		credits_text[#credits_text + 1] = fgettext("12 of the 65 screenshots are bundled in the " ..
			"app; the other 53 are downloaded on demand from Wikimedia " ..
			"Commons and kept in a temporary cache (10 files max). " ..
			"Their credit is shown on screen while the image is displayed.") .. "\n\n"

		credits_text[#credits_text + 1] = fgettext("Core Developers") .. "\n"
		prepare_credits(credits_text, credits.core_developers)
		credits_text[#credits_text + 1] = "\n" .. fgettext("Core Team") .. "\n"
		prepare_credits(credits_text, credits.core_team)
		credits_text[#credits_text + 1] = "\n" .. fgettext("Active Contributors") .. "\n"
		prepare_credits(credits_text, credits.contributors)
		credits_text[#credits_text + 1] = "\n" .. fgettext("Previous Core Developers") .. "\n"
		prepare_credits(credits_text, credits.previous_core_developers)
		credits_text[#credits_text + 1] = "\n" .. fgettext("Previous Contributors") .. "\n"
		prepare_credits(credits_text, credits.previous_contributors)

		add("textarea[5.0,2.2;7.6,5.9;credits;;" ..
			lp.esc(table.concat(credits_text)) .. "]")

		return table.concat(fs)
	end,

	cbf_button_handler = function(this, fields, name, tabdata)
		if fields.share_debug then
			local path = core.get_user_path() .. DIR_DELIM .. "debug.txt"
			if core.share_file then
				core.share_file(path)
			end
		end

		if fields.userdata then
			if core.open_dir then
				core.open_dir(core.get_user_path())
			end
		end

		if fields.homepage then
			if core.open_url_dialog then
				core.open_url_dialog("https://www.luanti.org/")
			elseif core.open_url then
				core.open_url("https://www.luanti.org/")
			end
		end
	end,

	on_change = function(type)
		if type == "ENTER" then
			mm_game_theme.set_engine()
		end
	end,
}
