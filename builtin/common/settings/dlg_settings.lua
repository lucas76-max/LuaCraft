-- Luanti
-- Copyright (C) 2022 rubenwardy
-- SPDX-License-Identifier: LGPL-2.1-or-later


local path = core.get_builtin_path() .. "common" .. DIR_DELIM .. "settings" .. DIR_DELIM

local component_funcs =  dofile(path .. "components.lua")
local shadows_component =  dofile(path .. "shadows_component.lua")

local loaded = false
local info_icon_path = core.formspec_escape(defaulttexturedir .. "settings_info.png")
local reset_icon_path = core.formspec_escape(defaulttexturedir .. "settings_reset.png")
local all_pages = {}
local page_by_id = {}
local filtered_pages = all_pages
local filtered_page_by_id = page_by_id
-- Extra components that will automatically appear alongside a specific setting
-- [setting name] = { before = { <component>, ... }, after = { <component>, ... } }
local extra_components = {}


local function get_setting_info(name)
	for _, entry in ipairs(core.full_settingtypes) do
		if entry.type ~= "category" and entry.name == name then
			return entry
		end
	end

	return nil
end


local function add_page(page)
	assert(type(page.id) == "string")
	assert(type(page.title) == "string")
	assert(page.section == nil or type(page.section) == "string")
	assert(type(page.content) == "table")

	assert(not page_by_id[page.id], "Page " .. page.id .. " already registered")

	all_pages[#all_pages + 1] = page
	page_by_id[page.id] = page
	return page
end


local function load_settingtypes()
	local page = nil
	local section = nil
	local function ensure_page_started()
		if not page then
			page = add_page({
				id = (section or "general"):lower():gsub(" ", "_"),
				-- TRANSLATORS: Category for general settings
				title = section or fgettext_ne("General"),
				section = section,
				content = {},
			})
		end
	end

	for _, entry in ipairs(core.full_settingtypes) do
		if entry.type == "category" then
			if entry.level == 0 then
				section = entry.name
				page = nil
			elseif entry.level == 1 then
				page = {
					id = ((section and section .. "_" or "") .. entry.name):lower():gsub(" ", "_"),
					title = entry.readable_name or entry.name,
					section = section,
					content = {},
				}

				page = add_page(page)
			elseif entry.level == 2 then
				ensure_page_started()
				page.content[#page.content + 1] = {
					heading = fgettext_ne(entry.readable_name or entry.name),
				}
			end
		else
			ensure_page_started()
			page.content[#page.content + 1] = entry.name
		end
	end
end


local function load()
	if loaded then
		return
	end
	loaded = true

	core.full_settingtypes = settingtypes.parse_config_file(false, true)

	local touchscreen_layout = {
		query_text = fgettext_ne("Touchscreen layout"),
		requires = {
			touchscreen = true,
		},
		context = "client",
		get_formspec = function(self, avail_w)
			local btn_w = math.min(avail_w, 6)
			return ("button[0,0;%f,0.8;btn_touch_layout;%s]"):format(btn_w, fgettext("Touchscreen layout")), 0.8
		end,
		on_submit = function(self, fields)
			if fields.btn_touch_layout then
				core.show_touchscreen_layout()
			end
		end,
	}

	-- LuaCraft: quick in-game settings, touch controls, gamepad and
	-- interface scale pages. They appear in the General group, in this order.
	add_page({
		id = "ingame",
		title = "In-game",
		section = nil,
		content = {
			{
				id = "__ingame",
				query_text = "in-game en jeu quick settings viewing range " ..
					"distance de vue sensitivity sensibilite debug fps " ..
					"autojump double tap",
				get_formspec = function(self, avail_w)
					return "label[0,0;" .. fgettext("In-game") .. "]", 0.4
				end,
				on_submit = function(self, fields)
					return false
				end,
			},
			"viewing_range",
			"mouse_sensitivity",
			"touchscreen_sensitivity",
			"touch_controls",
			"autojump",
			"doubletap_jump",
			"show_debug",
			"fps_max",
		},
	})

	add_page({
		id = "touch",
		title = "Touch controls",
		section = nil,
		content = {
			{
				id = "__touch",
				query_text = "touch controls commandes tactiles layout " ..
					"disposition button size taille boutons opacity " ..
					"transparence joystick touchscreen tactile",
				get_formspec = function(self, avail_w)
					return "label[0,0;" .. fgettext("Touch controls") .. "]", 0.4
				end,
				on_submit = function(self, fields)
					return false
				end,
			},
			"fixed_virtual_joystick",
			"virtual_joystick_triggers_aux1",
			"touch_long_tap_delay",
			"touchscreen_threshold",
		},
	})

	add_page({
		id = "gamepad",
		title = "Gamepad",
		section = nil,
		content = {
			{
				id = "__gamepad",
				query_text = "gamepad manette bluetooth controller joystick dead zone sensitivity sensibilite buttons boutons",
				get_formspec = function(self, avail_w)
					return "label[0,0;" .. fgettext("Gamepad") .. "]", 0.4
				end,
				on_submit = function(self, fields)
					return false
				end,
			},
			"joystick_inner_deadzone",
			"joystick_outer_deadzone",
			"joystick_frustum_sensitivity",
			"repeat_joystick_button_time",
		},
	})

	add_page({
		id = "interface",
		title = "Interface",
		section = nil,
		content = {
			{
				id = "__interface",
				query_text = "interface echelle scale taille size font police hud name tags",
				get_formspec = function(self, avail_w)
					return "label[0,0;" .. fgettext("Interface") .. "]", 0.4
				end,
				on_submit = function(self, fields)
					return false
				end,
			},
			"font_size",
			"hud_scaling",
			"show_nametag_backgrounds",
		},
	})

	-- LuaCraft: dedicated page with a direct language picker.
	-- The title is kept as English msgid and translated when rendered.
	add_page({
		id = "language",
		title = "Language",
		section = nil,
		content = {
			{
				id = "__language",
				query_text = "Language " .. fgettext_ne("Language"),
				get_formspec = function(self, avail_w)
					return "label[0,0;" .. fgettext("Language") .. "]", 0.4
				end,
				on_submit = function(self, fields)
					return false
				end,
			},
		},
	})

	-- LuaCraft: saved server logins (stored in the encrypted Android vault).
	add_page({
		id = "logins",
		title = "Saved logins",
		section = nil,
		content = {
			{
				id = "__logins",
				query_text = "Saved logins password server login",
				get_formspec = function(self, avail_w)
					return "label[0,0;" .. fgettext("Saved logins") .. "]", 0.4
				end,
				on_submit = function(self, fields)
					return false
				end,
			},
		},
	})

	add_page({
		id = "accessibility",
		title = "Accessibility",
		content = {
			{ heading = fgettext_ne("General") },
			"font_size",
			"chat_font_size",
			"gui_scaling",
			"hud_scaling",
			"show_nametag_backgrounds",
			{ heading = fgettext_ne("Chat") },
			"console_height",
			"console_alpha",
			"console_color",
			{ heading = fgettext_ne("Controls") },
			"autojump",
			"safe_dig_and_place",
			{ heading = fgettext_ne("Movement") },
			"arm_inertia",
			"view_bobbing_amount",
			{ heading = fgettext_ne("Damage") },
			"hurt_flash_enabled"
		},
	})

	load_settingtypes()

	-- insert after "touch_controls"
	table.insert(page_by_id.controls_touchscreen.content, 2, touchscreen_layout)

	extra_components["secure.trusted_mods"] = {
		before = {
			component_funcs.note(fgettext_ne(
				"Any mods listed in \"Trusted Mods\" will have unrestricted access to "..
				"user data and programs on your device. This is not normally needed. "..
				"Make sure you can trust the mod's code and its author beforehand!"
			), "#e42", 3)
		}
	}

	extra_components["enable_dynamic_shadows"] = {
		after = { shadows_component }
	}

	extra_components["enable_auto_exposure"] = {
		after = {
			--[[ TRANSLATORS: "automatic exposure" refers to light. This note
			will be displayed for the graphics setting 'enable_auto_exposure' ]]
			component_funcs.note(fgettext_ne("(The game will need to enable automatic exposure as well)"))
		}
	}
	extra_components["enable_bloom"] = {
		after = {
			component_funcs.note(fgettext_ne("(The game will need to enable bloom as well)"))
		}
	}
	extra_components["enable_volumetric_lighting"] = {
		after = {
			component_funcs.note(fgettext_ne("(The game will need to enable volumetric lighting as well)"))
		}
	}

	-- These must not be translated, as they need to show in the local
	-- language no matter the user's current language.
	-- This list must be kept in sync with src/unsupported_language_list.txt.
	get_setting_info("language").option_labels = {
		[""] = fgettext_ne("(Use system language)"),
		--ar = " [ar]", blacklisted
		be = "Беларуская [be]",
		bg = "Български [bg]",
		ca = "Català [ca]",
		cs = "Česky [cs]",
		cy = "Cymraeg [cy]",
		da = "Dansk [da]",
		de = "Deutsch [de]",
		--dv = " [dv]", blacklisted
		el = "Ελληνικά [el]",
		en = "English [en]",
		eo = "Esperanto [eo]",
		es = "Español [es]",
		et = "Eesti [et]",
		eu = "Euskara [eu]",
		fi = "Suomi [fi]",
		fil = "Wikang Filipino [fil]",
		fr = "Français [fr]",
		gd = "Gàidhlig [gd]",
		gl = "Galego [gl]",
		--he = " [he]", blacklisted
		--hi = " [hi]", blacklisted
		hu = "Magyar [hu]",
		id = "Bahasa Indonesia [id]",
		it = "Italiano [it]",
		ja = "日本語 [ja]",
		jbo = "Lojban [jbo]",
		kk = "Қазақша [kk]",
		--kn = " [kn]", blacklisted
		ko = "한국어 [ko]",
		ky = "Kırgızca / Кыргызча [ky]",
		lt = "Lietuvių [lt]",
		lv = "Latviešu [lv]",
		mn = "Монгол [mn]",
		mr = "मराठी [mr]",
		ms = "Bahasa Melayu [ms]",
		--ms_Arab = " [ms_Arab]", blacklisted
		nb = "Norsk Bokmål [nb]",
		nl = "Nederlands [nl]",
		nn = "Norsk Nynorsk [nn]",
		oc = "Occitan [oc]",
		pl = "Polski [pl]",
		pt = "Português [pt]",
		pt_BR = "Português do Brasil [pt_BR]",
		ro = "Română [ro]",
		ru = "Русский [ru]",
		sk = "Slovenčina [sk]",
		sl = "Slovenščina [sl]",
		sr_Cyrl = "Српски [sr_Cyrl]",
		sr_Latn = "Srpski (Latinica) [sr_Latn]",
		sv = "Svenska [sv]",
		sw = "Kiswahili [sw]",
		--th = " [th]", blacklisted
		tr = "Türkçe [tr]",
		tt = "Tatarça [tt]",
		uk = "Українська [uk]",
		vi = "Tiếng Việt [vi]",
		zh_CN = "中文 (简体) [zh_CN]",
		zh_TW = "正體中文 (繁體) [zh_TW]",
	}

	get_setting_info("touch_controls").option_labels = {
		-- TRANSLATORS: Automatic
		["auto"] = fgettext_ne("Auto"),
		["true"] = fgettext_ne("Enabled"),
		["false"] = fgettext_ne("Disabled"),
	}

	get_setting_info("touch_interaction_style").option_labels = {
		-- TRANSLATORS: Touchscreen interaction style
		["tap"] = fgettext_ne("Tap"),
		-- TRANSLATORS: Touchscreen interaction style
		["tap_crosshair"] = fgettext_ne("Tap with crosshair"),
		-- TRANSLATORS: Touchscreen interaction style
		["buttons_crosshair"] = fgettext("Buttons with crosshair"),
	}

	get_setting_info("touch_punch_gesture").option_labels = {
		-- TRANSLATORS: Touchscreen gesture
		["short_tap"] = fgettext_ne("Short tap"),
		-- TRANSLATORS: Touchscreen gesture
		["long_tap"] = fgettext_ne("Long tap"),
	}
end


-- LuaCraft: extra search keywords for the settings shown on the new
-- dedicated pages (English msgids and French words).
local lp_setting_keywords = {
	viewing_range = "in-game en jeu quick distance de vue",
	mouse_sensitivity = "in-game en jeu sensitivity sensibilite",
	touchscreen_sensitivity = "in-game en jeu touch tactile sensitivity sensibilite",
	touch_controls = "in-game en jeu touch tactile",
	autojump = "in-game en jeu",
	doubletap_jump = "in-game en jeu fly vol",
	show_debug = "in-game en jeu debug fps",
	fps_max = "in-game en jeu fps",
	fixed_virtual_joystick = "touch tactile joystick commandes",
	virtual_joystick_triggers_aux1 = "touch tactile joystick",
	touch_long_tap_delay = "touch tactile",
	touchscreen_threshold = "touch tactile",
	joystick_inner_deadzone = "gamepad manette bluetooth controller joystick",
	joystick_outer_deadzone = "gamepad manette bluetooth controller joystick",
	joystick_frustum_sensitivity = "gamepad manette bluetooth controller joystick sensitivity sensibilite",
	repeat_joystick_button_time = "gamepad manette bluetooth controller joystick",
	font_size = "interface echelle scale size police",
	hud_scaling = "interface echelle scale hud",
	show_nametag_backgrounds = "interface name tags",
}

-- See if setting matches keywords
local function get_setting_match_weight(entry, query_keywords)
	local setting_score = 0
	local extra = lp_setting_keywords[entry.name]
	for _, keyword in ipairs(query_keywords) do
		if string.find(entry.name:lower(), keyword, 1, true) then
			setting_score = setting_score + 1
		end

		if entry.readable_name and
				string.find(fgettext(entry.readable_name):lower(), keyword, 1, true) then
			setting_score = setting_score + 1
		end

		if entry.comment and
				string.find(fgettext_ne(entry.comment):lower(), keyword, 1, true) then
			setting_score = setting_score + 1
		end

		if extra and string.find(extra, keyword, 1, true) then
			setting_score = setting_score + 1
		end
	end

	return setting_score
end


local function filter_page_content(page, query_keywords)
	if #query_keywords == 0 then
		return page.content, 0
	end

	local retval = {}
	local i = 1
	local max_weight = 0
	for _, content in ipairs(page.content) do
		if type(content) == "string" then
			local setting = get_setting_info(content)
			assert(setting, "Unknown setting: " .. content)

			local weight = get_setting_match_weight(setting, query_keywords)
			if weight > 0 then
				max_weight = math.max(max_weight, weight)
				retval[i] = content
				i = i + 1
			end
		elseif type(content) == "table" and content.query_text then
			for _, keyword in ipairs(query_keywords) do
				local text = content.query_text:lower()
				if string.find(text, keyword, 1, true) then
					max_weight = math.max(max_weight, 2)
					retval[i] = content
					i = i + 1
					break
				end
			end
		end
	end
	return retval, max_weight
end


local function update_filtered_pages(query)
	query = query or ""
	filtered_pages = {}
	filtered_page_by_id = {}

	local query_keywords = {}
	for word in query:lower():gmatch("%S+") do
		table.insert(query_keywords, word)
	end

	local best_page = nil
	local best_page_weight = -1

	for _, page in ipairs(all_pages) do
		local content, page_weight = filter_page_content(page, query_keywords)
		if page_has_contents(page, content) then
			local new_page = table.copy(page)
			new_page.content = content

			filtered_pages[#filtered_pages + 1] = new_page
			filtered_page_by_id[new_page.id] = new_page

			if page_weight > best_page_weight then
				best_page = new_page
				best_page_weight = page_weight
			end
		end
	end

	return best_page and best_page.id or nil
end


local shown_contexts = {
	common = true,
	client = true,
	server = INIT ~= "pause_menu" or core.is_internal_server(),
	world_creation = INIT ~= "pause_menu",
}

local function check_requirements(name, requires, context)
	if context and not shown_contexts[context] then
		return false
	end

	if requires == nil then
		return true
	end

	local touch_support = core.irrlicht_device_supports_touch()
	local touch_controls = core.settings:get("touch_controls")
	local touch_interaction_style = core.settings:get("touch_interaction_style")
	local shadows_support = core.driver_supports_shadows()
	local special = {
		android = PLATFORM == "Android",
		desktop = PLATFORM ~= "Android",
		touch_support = touch_support,
		-- When touch_controls is "auto", we don't know which input method will
		-- be used, so we show settings for both.
		touchscreen = touch_support and (touch_controls == "auto" or core.is_yes(touch_controls)),
		keyboard_mouse = not touch_support or (touch_controls == "auto" or not core.is_yes(touch_controls)),
		touch_interaction_style_tap = touch_interaction_style ~= "buttons_crosshair",
		shadows_support = shadows_support,
	}

	for req_key, req_value in pairs(requires) do
		if special[req_key] == nil then
			local required_setting = get_setting_info(req_key)
			if required_setting == nil then
				core.log("warning", "Unknown setting " .. req_key .. " required by " .. (name or "???"))
			elseif required_setting.type ~= "bool" then
				core.log("warning", "Setting " .. req_key .. " of type " .. required_setting.type ..
					" used as requirement by " .. (name or "???") .. ", only bool is allowed")
			end
			local actual_value = core.settings:get_bool(req_key,
				required_setting and core.is_yes(required_setting.default))
			if actual_value ~= req_value  then
				return false
			end
		elseif special[req_key] ~= req_value then
			return false
		end
	end

	return true
end


function page_has_contents(page, actual_content)
	local is_advanced =
			page.id:sub(1, #"client_and_server") == "client_and_server" or
			page.id:sub(1, #"mapgen") == "mapgen" or
			page.id:sub(1, #"advanced") == "advanced"
	local show_advanced = core.settings:get_bool("show_advanced")
	if is_advanced and not show_advanced then
		return false
	end

	for _, item in ipairs(actual_content) do
		if item == false or item.heading then --luacheck: ignore
			-- skip
		else
			return true
		end
	end

	return false
end


local function build_page_components(page)
	-- Filter settings based on requirements
	local content = {}
	local settings_off = {}
	local last_heading
	for _, item in ipairs(page.content) do
		if item == false then --luacheck: ignore
			-- skip
		elseif item.heading then
			last_heading = item
		else
			local name, requires, context
			local setting
			if type(item) == "string" then
				setting = get_setting_info(item)
				assert(setting, "Unknown setting: " .. item)
				name = setting.name
				requires = setting.requires
				context = setting.context
			elseif item.get_formspec then
				name = item.id
				requires = item.requires
				context = item.context
			else
				error("Unknown content in page: " .. dump(item))
			end

			if check_requirements(name, requires, context) then
				if last_heading then
					content[#content + 1] = last_heading
					last_heading = nil
				end
				local ex = extra_components[name]
				if ex and ex.before then
					table.insert_all(content, ex.before)
				end
				content[#content + 1] = item
				if ex and ex.after then
					table.insert_all(content, ex.after)
				end
			elseif setting then
				settings_off[#settings_off + 1] = setting
			end
		end
	end

	-- Create components
	local retval = {}
	for i, item in ipairs(content) do
		if type(item) == "string" then
			local setting = get_setting_info(item)
			local component_func = component_funcs[setting.type]
			assert(component_func, "Unknown setting type: " .. setting.type)
			retval[i] = component_func(setting)
		elseif item.get_formspec then
			retval[i] = item
		elseif item.heading then
			retval[i] = component_funcs.heading(item.heading)
		end
	end

	if #settings_off > 0 then
		retval[#retval + 1] = component_funcs.heading(fgettext_ne("Unavailable"),
			-- luacheck: ignore
			fgettext_ne("These settings are unavailable due to your platform, hardware or in combination with the current settings.")
		)
		retval[#retval + 1] = component_funcs.unavail_list(settings_off)
	end
	return retval
end


local formspec_show_hack = false


local function get_formspec_legacy(dialogdata)
	local page_id = dialogdata.page_id or "accessibility"
	local page = filtered_page_by_id[page_id]

	local extra_h = 1 -- not included in tabsize.height
	local tabsize = {
		width = core.settings:get_bool("touch_gui") and 16.5 or 15.5,
		height = core.settings:get_bool("touch_gui") and (10 - extra_h) or 12,
	}

	local scrollbar_w = core.settings:get_bool("touch_gui") and 0.6 or 0.4

	local left_pane_width = core.settings:get_bool("touch_gui") and 4.5 or 4.25
	local left_pane_padding = 0.25
	local search_width = left_pane_width + scrollbar_w - (0.75 * 2)

	local back_w = 3
	local checkbox_w = (tabsize.width - back_w - 2*0.2) / 2
	local show_technical_names = core.settings:get_bool("show_technical_names")
	local show_advanced = core.settings:get_bool("show_advanced")

	formspec_show_hack = not formspec_show_hack

	local lp = (INIT == "mainmenu" or INIT == "pause_menu") and
		rawget(_G, "lp_theme") or nil
	local fs = {
		"formspec_version[6]",
		"size[", tostring(tabsize.width), ",", tostring(tabsize.height + extra_h), "]",
		core.settings:get_bool("touch_gui") and "padding[0.01,0.01]" or "",
		lp and lp.dialog_body(tabsize.width, tabsize.height + extra_h) or "bgcolor[#0000]",

		-- HACK: this is needed to allow resubmitting the same formspec
		formspec_show_hack and " " or "",

		"box[0,0;", tostring(tabsize.width), ",", tostring(tabsize.height), ";#0000008C]",

		lp and lp.btn_style("back", "ghost") or "",
		("button[0,%f;%f,0.8;back;%s]"):format(
				tabsize.height + 0.2, back_w,
				-- TRANSLATORS: Button text to go back
				fgettext("Back")),

		lp and lp.bg(back_w + 0.2, tabsize.height + 0.2, checkbox_w, 0.8, "dark") or
			("box[%f,%f;%f,0.8;#0000008C]"):format(
			back_w + 0.2, tabsize.height + 0.2, checkbox_w),
		("checkbox[%f,%f;show_technical_names;%s;%s]"):format(
			back_w + 2*0.2, tabsize.height + 0.6,
			-- TRANSLATORS: Checkbox that toggles displaying the technical setting names
			fgettext("Show technical names"), tostring(show_technical_names)),

		lp and lp.bg(back_w + 2*0.2 + checkbox_w, tabsize.height + 0.2, checkbox_w, 0.8, "dark") or
			("box[%f,%f;%f,0.8;#0000008C]"):format(
			back_w + 2*0.2 + checkbox_w, tabsize.height + 0.2, checkbox_w),
		("checkbox[%f,%f;show_advanced;%s;%s]"):format(
			back_w + 3*0.2 + checkbox_w, tabsize.height + 0.6,
			fgettext("Show advanced settings"), tostring(show_advanced)),

		lp and lp.search_field(0.25, 0.25, search_width, 0.75, "search_query",
			dialogdata.query or "") or
			("field[0.25,0.25;" .. tostring(search_width) ..
			",0.75;search_query;;" .. core.formspec_escape(dialogdata.query or "") .. "]"),
		"field_enter_after_edit[search_query;true]",
		"field_close_on_enter[search_query;false]", -- for pause menu env
		"container[", tostring(search_width + 0.25), ", 0.25]",
			lp and lp.icon_button_style("search,search_clear", 2) or "",
			"image_button[0,0;0.75,0.75;", core.formspec_escape(defaulttexturedir .. "search.png"), ";search;]",
			"image_button[0.75,0;0.75,0.75;", core.formspec_escape(defaulttexturedir .. "clear.png"), ";search_clear;]",
			"tooltip[search;", fgettext("Search"), "]",
			-- TRANSLATORS: Tooltip of a button that clears input
			"tooltip[search_clear;", fgettext("Clear"), "]",
		"container_end[]",
		("scroll_container[0.25,1.25;%f,%f;leftscroll;vertical;0.1;0]"):format(
			left_pane_width, tabsize.height - 1.5),
		lp and "" or "style_type[button;border=false;bgcolor=#3333]",
		lp and "" or "style_type[button:hover;border=false;bgcolor=#6663]",
	}

	local y = 0
	local last_section = nil
	for _, other_page in ipairs(filtered_pages) do
		if other_page.section ~= last_section then
			if lp then
				fs[#fs + 1] = lp.micro(0.1, y + 0.08, fgettext(other_page.section),
					{ size = "*0.72", color = lp.C.muted })
			else
				fs[#fs + 1] = ("label[0.1,%f;%s]"):format(
					y + 0.41, core.colorize("#FFFFFF", fgettext(other_page.section)))
			end
			last_section = other_page.section
			y = y + 0.82
		end
		if lp then
			fs[#fs + 1] = lp.btn_style("page_" .. other_page.id,
				other_page.id == page_id and "primary" or "ghost",
				";font_size=*0.92")
		else
			fs[#fs + 1] = ("box[0,%f;%f,0.8;%s]"):format(
				y, left_pane_width-left_pane_padding, other_page.id == page_id and "#3A3A3A" or "#1A1A1A")
		end
		fs[#fs + 1] = ("button[0,%f;%f,0.8;page_%s;%s]")
			:format(y, left_pane_width-left_pane_padding, other_page.id, fgettext(other_page.title))
		y = y + 0.82
	end

	if #filtered_pages == 0 then
		fs[#fs + 1] = "label[0.1,0.41;"
		-- TRANSLATORS: No search results
		fs[#fs + 1] = fgettext("No results")
		fs[#fs + 1] = "]"
	end

	fs[#fs + 1] = "scroll_container_end[]"

	if y >= tabsize.height - 1.25 then
		fs[#fs + 1] = ("scrollbar[%f,1.25;%f,%f;vertical;leftscroll;%f]"):format(
				left_pane_width + 0.25, scrollbar_w, tabsize.height - 1.5, dialogdata.leftscroll or 0)
	end

	fs[#fs + 1] = lp and lp.button_type_style("ghost") or "style_type[button;border=;bgcolor=]"

	if not dialogdata.components then
		dialogdata.components = page and build_page_components(page) or {}
	end

	local right_pane_width = tabsize.width - left_pane_width - 0.375 - 2*scrollbar_w - 0.25
	fs[#fs + 1] = ("scroll_container[%f,0;%f,%f;rightscroll;vertical;0.1;0.25]"):format(
			tabsize.width - right_pane_width - scrollbar_w, right_pane_width, tabsize.height)

	y = 0.25
	for i, comp in ipairs(dialogdata.components) do
		fs[#fs + 1] = ("container[0,%f]"):format(y)

		local avail_w = right_pane_width - 0.25
		if not comp.full_width then
			avail_w = avail_w - 1.4
		end
		if comp.max_w then
			avail_w = math.min(avail_w, comp.max_w)
		end

		local comp_fs, used_h = comp:get_formspec(avail_w)
		fs[#fs + 1] = comp_fs

		fs[#fs + 1] = "style_type[image_button;border=false;padding=]"

		local show_reset = comp.resettable and comp.setting
		local show_info = comp.info_text and comp.info_text ~= ""
		if show_reset or show_info then
			-- ensure there's enough space for reset/info
			used_h = math.max(used_h, 0.5)
		end
		local info_reset_y = used_h / 2 - 0.25

		if show_reset then
			local default = comp.setting.default

			if comp.setting.type == "bool" then
				if default == "true" then
					default = fgettext_ne("Enabled")
				elseif default == "false" then
					default = fgettext_ne("Disabled")
				end
			elseif comp.setting.type == "key" then
				local keys = default:split("|")
				for k, v in pairs(keys) do
					keys[k] = core.get_key_description(v)
				end
				if #keys > 0 then
					default = table.concat(keys, " | ")
				else
					-- TRANSLATORS: Indicates that the action does not have a corresponding keybinding.
					default = fgettext_ne("Not bound")
				end
			else
				local sinfo = get_setting_info(comp.setting.name)
				if sinfo and sinfo.option_labels and sinfo.option_labels[default] then
					default = sinfo.option_labels[default]
				elseif default == "" then
					-- TRANSLATORS: Shown when a default setting is the empty string
					default = fgettext_ne("<empty>")
				end
			end

			local reset_tooltip = default and
					-- TRANSLATORS: $1 will be replaced with a default setting value
					fgettext("Reset setting to default: $1", tostring(default)) or
					fgettext("Reset setting to default")
			fs[#fs + 1] = ("image_button[%f,%f;0.5,0.5;%s;%s;]"):format(
					right_pane_width - 1.4, info_reset_y, reset_icon_path, "reset_" .. i)
			fs[#fs + 1] = ("tooltip[%s;%s]"):format("reset_" .. i, reset_tooltip)
		end

		if show_info then
			local info_x = right_pane_width - 0.75
			fs[#fs + 1] = ("image[%f,%f;0.5,0.5;%s]"):format(info_x, info_reset_y, info_icon_path)
			fs[#fs + 1] = ("tooltip[%f,%f;0.5,0.5;%s]"):format(info_x, info_reset_y, fgettext(comp.info_text))
		end

		fs[#fs + 1] = "style_type[image_button;border=;padding=]"

		fs[#fs + 1] = "container_end[]"

		if used_h > 0 then
			local spacing = 0.25
			local next_comp = dialogdata.components[i + 1]
			if next_comp and next_comp.spacing then
				spacing = next_comp.spacing
			end

			y = y + used_h + spacing
		end
	end

	fs[#fs + 1] = "scroll_container_end[]"

	if y >= tabsize.height then
		fs[#fs + 1] = ("scrollbar[%f,0;%f,%f;vertical;rightscroll;%f]"):format(
				tabsize.width - scrollbar_w, scrollbar_w, tabsize.height, dialogdata.rightscroll or 0)
	end

	return table.concat(fs, "")
end


--------------------------------------------------------------------------------
-- LuaCraft: settings dialog in the style of the native monochrome menu.
--------------------------------------------------------------------------------
local function lp_get_label(setting)
	if not core.settings:get_bool("show_technical_names") and setting.readable_name then
		return fgettext(setting.readable_name)
	end
	return setting.name
end

local function lp_esc(text)
	return core.formspec_escape(tostring(text or ""))
end

local function lp_utf8_len(text)
	if utf8 and utf8.len then
		local n = utf8.len(text)
		if n then
			return n
		end
	end
	return #text
end

local function lp_wrap(text, text_w, size_mult)
	text = tostring(text or "")
	local max_chars = math.max(8, math.floor(text_w / (0.34 * (size_mult or 1.0))))
	if lp_utf8_len(text) <= max_chars then
		return { text }
	end
	return core.wrap_text(text, max_chars, true)
end

local function lp_btn_width(text, min_w, mult)
	return math.max(min_w, lp_utf8_len(tostring(text or "")) * 0.34 * (mult or 1.0) + 0.56)
end

local function lp_field_style(lp, name, size_mult)
	return "style[" .. name .. ";border=false;bgcolor=#00000000;textcolor=" ..
		lp.C.title .. ";font_size=*" .. string.format("%.2f", size_mult or 1.15) .. "]"
end

local function lp_field_bg(lp, x, y, w, h)
	return "background9[" .. lp.rect(x, y, w, h) .. ";" ..
		lp.tex("lp_field.png") .. ";false;12]"
end

local function lp_default_text(setting)
	local default = setting.default
	if default == nil then
		return nil
	end
	if setting.type == "bool" then
		if default == "true" then
			return fgettext_ne("Enabled")
		elseif default == "false" then
			return fgettext_ne("Disabled")
		end
	elseif setting.type == "key" then
		local keys = default:split("|")
		local out = {}
		for _, k in ipairs(keys) do
			if k ~= "" then
				out[#out + 1] = core.get_key_description(k)
			end
		end
		if #out > 0 then
			return table.concat(out, " | ")
		end
		return fgettext_ne("Not bound")
	else
		local sinfo = get_setting_info(setting.name)
		if sinfo and sinfo.option_labels and sinfo.option_labels[default] then
			return sinfo.option_labels[default]
		elseif default == "" then
			return fgettext_ne("<empty>")
		end
	end
	return tostring(default)
end

--------------------------------------------------------------------------------
-- LuaCraft: settings model shared by the native C++ Settings screen and by
-- the LuaCraft formspec renderer (in-game settings, classic menu fallback).
--------------------------------------------------------------------------------
local lp_button_handler

local function lp_current_value(setting)
	local value = core.settings:get(setting.name)
	if value == nil then
		value = setting.default
	end
	return value
end

local function lp_flags_state(setting)
	local state = {}
	for _, p in ipairs(setting.possible or {}) do
		state[p] = false
	end
	local function apply(str)
		for _, raw in ipairs((str or ""):split(",")) do
			local f = raw:trim()
			if f:sub(1, 2) == "no" then
				if state[f:sub(3)] ~= nil then
					state[f:sub(3)] = false
				end
			elseif state[f] ~= nil then
				state[f] = true
			end
		end
	end
	apply(setting.default)
	local cur = core.settings:get(setting.name)
	if cur then
		apply(cur)
	end
	return state
end

local function lp_step_for(setting)
	if setting.type == "int" then
		if setting.min and setting.max and (setting.max - setting.min) >= 40 then
			return math.max(1, math.floor((setting.max - setting.min) / 20))
		end
		return 1
	elseif setting.type == "float" then
		if setting.min and setting.max then
			local span = setting.max - setting.min
			if span <= 2 then
				return 0.05
			elseif span <= 20 then
				return 0.1
			end
			return 1
		end
		return 0.1
	end
	return 1
end

local function lp_login_entries(data)
	local mod = rawget(_G, "lp_logins")
	if not (mod and mod.available()) then
		return {}, false
	end
	local pending = data and data.pending_login_del
	local out = {}
	for idx, e in ipairs(mod.list()) do
		local is_pending = pending and pending.address == e.address and
			tonumber(pending.port) == tonumber(e.port) and
			(pending.name or "") == (e.name or "")
		local accounts = mod.accounts and mod.accounts(e.address, e.port) or nil
		local nacc = 1
		if accounts then
			nacc = #accounts
		end
		out[#out + 1] = {
			idx = idx,
			address = e.address,
			port = e.port,
			name = e.name or "",
			accounts = nacc,
			pending = is_pending and true or false,
		}
	end
	return out, true
end

local function lp_choice_item(id, action, label, options, note)
	local opts = {}
	for k, o in ipairs(options) do
		opts[k] = { label = o[1], active = o[2] and true or false }
	end
	return {
		kind = "choices",
		id = id,
		action = action,
		label = label,
		options = opts,
		note = note,
	}
end

local function lp_setting_item(setting, idx)
	local sname = setting.name
	local ctype = setting.type
	local item = {
		kind = "setting",
		idx = idx,
		name = sname,
		type = ctype,
		label = lp_get_label(setting),
		desc = setting.comment and fgettext_ne(setting.comment) or "",
		default_text = lp_default_text(setting) or "",
		has_value = core.settings:has(sname) and true or false,
		resetable = core.settings:has(sname) and true or false,
	}
	if ctype == "bool" then
		item.value = core.settings:get_bool(sname, core.is_yes(setting.default)) and true or false
	elseif ctype == "enum" then
		local sel = lp_current_value(setting)
		local labels_e = setting.option_labels or {}
		local values = {}
		local selected = 1
		for k, opt in ipairs(setting.values or {}) do
			values[k] = { value = tostring(opt), label = fgettext(labels_e[opt] or tostring(opt)) }
			if opt == sel then
				selected = k
			end
		end
		item.values = values
		item.selected = selected
		item.value = tostring(sel or "")
	elseif ctype == "flags" then
		local state = lp_flags_state(setting)
		local possible = {}
		for k, p in ipairs(setting.possible or {}) do
			possible[k] = { name = p, label = fgettext(p), on = state[p] and true or false }
		end
		item.possible = possible
	elseif ctype == "v3f" then
		local vec = vector.from_string(lp_current_value(setting) or "0,0,0")
		item.value = string.format("%g,%g,%g", vec.x or 0, vec.y or 0, vec.z or 0)
	elseif ctype == "int" or ctype == "float" then
		item.value = tostring(lp_current_value(setting) or "0")
		item.min = setting.min
		item.max = setting.max
		item.step = lp_step_for(setting)
	elseif ctype == "string" or ctype == "path" or ctype == "filepath" then
		item.value = tostring(lp_current_value(setting) or "")
	elseif ctype == "key" then
		local keys = (lp_current_value(setting) or ""):split("|")
		local out = {}
		for _, k in ipairs(keys) do
			if k ~= "" then
				out[#out + 1] = core.get_key_description(k)
			end
		end
		item.value = #out > 0 and table.concat(out, " | ") or fgettext("Not bound")
	elseif ctype == "noise_params_2d" or ctype == "noise_params_3d" then
		item.value = ""
	else
		item.value = tostring(lp_current_value(setting) or "")
	end
	return item
end

local function lp_settings_build_model(data)
	load()
	local page_id = data.page_id
	local page = filtered_page_by_id[page_id]
	if not data.components then
		data.components = page and build_page_components(page) or {}
	end
	local pages = {}
	for _, p in ipairs(filtered_pages) do
		pages[#pages + 1] = {
			id = p.id,
			title = fgettext(p.title),
			section = fgettext(p.section or "General"),
		}
	end
	local items = {}
	local function add(item)
		items[#items + 1] = item
	end
	for i, comp in ipairs(data.components) do
		local s = comp.setting
		local cid = comp.id
		if comp.heading_text then
			add({ kind = "heading", text = fgettext(comp.heading_text) })
		elseif comp.unavail_list then
			local names = {}
			for _, st in ipairs(comp.unavail_list) do
				names[#names + 1] = lp_get_label(st)
			end
			add({ kind = "note", text = fgettext("Unavailable: ") .. table.concat(names, ", ") })
		elseif comp.note_text then
			add({ kind = "note", text = fgettext(comp.note_text) })
		elseif cid == "__ingame" then
			local vr = math.floor((tonumber(core.settings:get("viewing_range")) or 200) + 0.5)
			vr = math.max(20, math.min(4000, vr))
			add({
				kind = "view_range",
				label = fgettext("Viewing range"),
				value = vr,
				desc = fgettext("These settings apply in game."),
			})
		elseif cid == "__touch" then
			add({
				kind = "button",
				action = "touch_layout",
				name = "touch_layout",
				label = fgettext("Edit touch layout"),
				primary = true,
				desc = fgettext("Customize the touch controls: layout, button size and opacity."),
			})
			local scale = tonumber(core.settings:get("lp_touch_scale")) or 1.0
			add(lp_choice_item("touch_size", "touch_size", fgettext("Button size"), {
				{ fgettext("Small"), math.abs(scale - 0.85) < 0.03 },
				{ fgettext("Normal"), math.abs(scale - 1.0) < 0.03 },
				{ fgettext("Large"), math.abs(scale - 1.2) < 0.03 },
				{ fgettext("Very large"), math.abs(scale - 1.4) < 0.03 },
			}, fgettext("Changes apply immediately in game.")))
			local opacity = tonumber(core.settings:get("lp_touch_opacity")) or 1.0
			add(lp_choice_item("touch_opacity", "touch_opacity", fgettext("Button opacity"), {
				{ "50 %", math.abs(opacity - 0.5) < 0.03 },
				{ "75 %", math.abs(opacity - 0.75) < 0.03 },
				{ "100 %", math.abs(opacity - 1.0) < 0.03 },
			}, nil))
		elseif cid == "__gamepad" then
			add({
				kind = "note",
				text = fgettext("Bluetooth and USB gamepads are supported. " ..
					"In game: left stick moves, right stick looks, A jumps, " ..
					"B sneaks, X uses Aux1, Y opens the inventory, Start opens " ..
					"the pause menu, Back toggles the minimap, LB/RB change " ..
					"the hotbar slot, triggers dig and place. In the native menu " ..
					"and pause menu: D-pad navigates, A confirms, B goes back."),
			})
			add({
				kind = "note",
				text = fgettext("Connect the gamepad in the Bluetooth " ..
					"settings of the device, then start LuaCraft."),
			})
		elseif cid == "__interface" then
			add({
				kind = "note",
				text = fgettext("Choose the interface size. It applies to the " ..
					"native menu, pause menu, loading screen and Lua interfaces."),
			})
			local cur = tonumber(core.settings:get("lp_ui_scale")) or 1.0
			add(lp_choice_item("ui_scale", "ui_scale", fgettext("Interface scale"), {
				{ fgettext("Small"), math.abs(cur - 0.85) < 0.03 },
				{ fgettext("Normal"), math.abs(cur - 1.0) < 0.03 },
				{ fgettext("Large"), math.abs(cur - 1.15) < 0.03 },
				{ fgettext("Very large"), math.abs(cur - 1.3) < 0.03 },
			}, nil))
		elseif cid == "__language" then
			local lang = get_setting_info("language")
			local labels = (lang and lang.option_labels) or {}
			local current = core.settings:get("language") or ""
			local options = {}
			for _, value in ipairs((lang and lang.values) or {}) do
				local name = labels[value]
				if value == "" then
					name = fgettext("(Use system language)")
				end
				options[#options + 1] = {
					value = value,
					label = name or value,
					active = (value == current) and true or false,
				}
			end
			add({
				kind = "language",
				intro = fgettext("Choose the interface language."),
				options = options,
				note = fgettext("The language is applied immediately."),
			})
		elseif cid == "__logins" then
			local remember = core.settings:get_bool("lp_remember_passwords") and true or false
			local entries, available = lp_login_entries(data)
			add({
				kind = "logins",
				remember = remember,
				available = available,
				entries = entries,
				intro = fgettext("Passwords are saved encrypted on this device when you tap Join with 'Remember password' on."),
				toggle_label = fgettext("Remember passwords") .. ": " ..
					(remember and fgettext("ON") or fgettext("OFF")),
				unavailable_text = fgettext("Password saving is not available on this device."),
				empty_text = fgettext("No saved server."),
				confirm_text = fgettext("Delete this saved login?"),
				delete_label = fgettext("Delete"),
				cancel_label = fgettext("Cancel"),
				account_text = fgettext("Account"),
			})
		elseif cid == "touchscreen_layout" then
			add({
				kind = "button",
				action = "touch_layout",
				name = "touch_layout",
				label = fgettext("Touchscreen layout"),
				primary = false,
				desc = "",
			})
		elseif s and not (page_id == "ingame" and s.name == "viewing_range") then
			add(lp_setting_item(s, i))
		end
	end
	return {
		pages = pages,
		page = page and { id = page.id, title = fgettext(page.title) } or nil,
		items = items,
		query = data.query or "",
		advanced = core.settings:get_bool("show_advanced") and true or false,
		technical = core.settings:get_bool("show_technical_names") and true or false,
	}
end

local function lp_settings_prepare(data, opts)
	load()
	opts = opts or {}
	if not data.page_id then
		data.query = data.query or ""
		data.page_id = update_filtered_pages(data.query)
	end
	local query = opts.query
	if query ~= nil and query ~= (data.query or "") then
		data.query = query
		data.components = nil
		data.pending_login_del = nil
		data.leftscroll = 0
		data.rightscroll = 0
		data.page_id = update_filtered_pages(query)
	end
	if opts.page and opts.page ~= "" and filtered_page_by_id[opts.page] and
			opts.page ~= data.page_id then
		data.page_id = opts.page
		data.components = nil
		data.pending_login_del = nil
		data.rightscroll = 0
	end
	if not filtered_page_by_id[data.page_id] then
		data.page_id = update_filtered_pages(data.query or "")
	end
	return lp_settings_build_model(data)
end

local function get_formspec_lp(dialogdata, lp)
	local model = lp_settings_prepare(dialogdata, {})
	local C = lp.C
	local win = core.get_window_info and core.get_window_info() or nil
	local maxw = (win and win.max_formspec_size and win.max_formspec_size.x) or lp.W
	local maxh = (win and win.max_formspec_size and win.max_formspec_size.y) or lp.H
	local pad = 0.03
	local W = maxw * (1 - 2 * pad)
	local H = maxh * (1 - 2 * pad)
	local m = 0.50
	local GAP = 0.42

	local fs = {
		"formspec_version[6]",
		"size[" .. lp.n(W) .. "," .. lp.n(H) .. "]",
		"anchor[0.5,0.5]",
		"padding[" .. lp.n(pad) .. "," .. lp.n(pad) .. "]",
		lp.dialog_body(W, H),
	}
	local function add(...)
		for i = 1, select("#", ...) do
			local v = select(i, ...)
			if v and v ~= "" then
				fs[#fs + 1] = v
			end
		end
	end

	-- Header: title, search field and its two icon buttons.
	add(lp.label(m, m - 0.02, fgettext("Settings"),
		{ size = "*2.00", bold = true, color = C.title }))
	local icon_sz = 1.10
	local field_h = 1.10
	local search_w = math.min(9.0, math.max(4.5, W * 0.30))
	local clear_x = W - m - icon_sz
	local search_x = clear_x - icon_sz - 0.08
	local field_x = search_x - 0.12 - search_w
	local hy = m - 0.04
	add(lp.icon_button("search", search_x, hy, icon_sz, "search.png", fgettext("Search")))
	add(lp.icon_button("search_clear", clear_x, hy, icon_sz, "clear.png", fgettext("Clear")))
	add(lp_field_style(lp, "search_query", 1.12))
	add(lp_field_bg(lp, field_x, hy, search_w, field_h))
	add("field[" .. lp.rect(field_x + 0.20, hy + 0.12, search_w - 0.40, field_h - 0.24) ..
		";search_query;;" .. lp_esc(model.query) .. "]")
	add("field_enter_after_edit[search_query;true]")
	add("field_close_on_enter[search_query;false]")

	-- Body between header and footer.
	local header_h = 1.85
	local foot_h = 1.15
	local body_top = m + header_h
	local foot_y = H - m - foot_h
	local body_bottom = foot_y - 0.34
	local body_h = body_bottom - body_top
	if body_h < 2.0 then
		body_h = 2.0
		body_bottom = body_top + body_h
	end
	local bar_w = 0.22

	-- Left column: page list.
	local side_w = math.min(8.6, math.max(5.8, W * 0.25))
	add(lp.bg(m, body_top, side_w, body_h, "card"))
	local sb_x = m + 0.22
	local sb_y = body_top + 0.20
	local sb_w = side_w - 0.52
	local sb_h = body_h - 0.40
	local left_items = {}
	local ly = 0.04
	local last_section = nil
	for _, p in ipairs(model.pages) do
		if p.section ~= last_section then
			left_items[#left_items + 1] = lp.micro(0.10, ly + 0.06, p.section, { size = "*0.80" })
			ly = ly + 0.82
			last_section = p.section
		end
		local active = model.page and p.id == model.page.id
		left_items[#left_items + 1] = lp.btn_style("page_" .. p.id,
			active and "primary" or "ghost", ";font_size=*0.94")
		left_items[#left_items + 1] = "button[" .. lp.rect(0.10, ly, sb_w - 0.22, 0.98) ..
			";page_" .. p.id .. ";" .. lp_esc(p.title) .. "]"
		ly = ly + 0.98 + 0.12
	end
	if #model.pages == 0 then
		left_items[#left_items + 1] = lp.label(0.16, ly + 0.06, fgettext("No results"),
			{ size = "*1.00", color = C.muted })
		ly = ly + 0.9
	end
	add("scroll_container[" .. lp.rect(sb_x, sb_y, sb_w, sb_h) .. ";leftscroll;vertical;0.12;0]")
	for _, s in ipairs(left_items) do
		add(s)
	end
	add("scroll_container_end[]")
	if ly > sb_h - 0.06 then
		add("scrollbar[" .. lp.rect(m + side_w - 0.42, sb_y, bar_w, sb_h) ..
			";vertical;leftscroll;" .. lp.n(dialogdata.leftscroll or 0) .. "]")
	end

	-- Right column: the selected page, as a clean list of rows.
	local cx = m + side_w + GAP
	local cw = W - m - cx
	add(lp.bg(cx, body_top, cw, body_h, "card"))
	local rx = cx + 0.42
	local rw = cw - 0.84
	local title = model.page and model.page.title or fgettext("No results")
	add(lp.label(rx, body_top + 0.24, title,
		{ size = "*1.55", bold = true, color = C.title, w = rw, h = 0.9 }))
	add(lp.line(rx, body_top + 1.02, rw))

	local content_y = body_top + 1.20
	local content_h = (body_bottom - 0.18) - content_y
	local content_w = rw - bar_w - 0.14
	add("scroll_container[" .. lp.rect(rx, content_y, content_w, content_h) ..
		";rightscroll;vertical;0.12;0.10]")

	local CTRL_W = math.min(6.0, math.max(4.2, content_w * 0.40))
	local RESET_SZ = 0.72
	local reset_x = content_w - RESET_SZ
	local ctrl_x = reset_x - 0.16 - CTRL_W
	local text_w = ctrl_x - 0.36
	local btn_h = 1.10
	local cy = 0.0

	local function add_row_line()
		add(lp.line(0, cy, content_w, C.line_soft))
	end
	local function add_text_block(parts, ry, text, size_mult, color, width, bold)
		local lines = lp_wrap(text, width or content_w, size_mult or 1.0)
		for _, line in ipairs(lines) do
			parts[#parts + 1] = lp.label(0.0, ry, line,
				{ size = "*" .. string.format("%.2f", size_mult or 1.0), color = color or C.muted,
					bold = bold, w = width, h = 0.62 })
			ry = ry + (0.72 * (size_mult or 1.0) + 0.06)
		end
		return ry
	end
	-- Reset icon button. idx is the component index (1-based).
	local function lp_reset(idx, x, y)
		local comp = dialogdata.components[idx]
		if not (comp and comp.setting and core.settings:has(comp.setting.name)) then
			return
		end
		local default = lp_default_text(comp.setting)
		local tip = default and
			fgettext("Reset setting to default: $1", tostring(default)) or
			fgettext("Reset setting to default")
		add(lp.icon_button_style("reset_" .. idx, 2))
		add("image_button[" .. lp.rect(x, y, RESET_SZ, RESET_SZ) .. ";" ..
			lp.tex("settings_reset.png") .. ";reset_" .. idx .. ";]")
		add("tooltip[reset_" .. idx .. ";" .. lp_esc(tip) .. "]")
	end

	local function row_label_desc(label, desc, ry, width)
		local lines = lp_wrap(label, width, 1.12)
		for _, line in ipairs(lines) do
			add(lp.label(0.0, ry, line,
				{ size = "*1.12", bold = true, color = C.title, w = width, h = 0.62 }))
			ry = ry + 0.82
		end
		if desc and desc ~= "" then
			local dlines = lp_wrap(desc, width, 0.94)
			for _, line in ipairs(dlines) do
				add(lp.label(0.0, ry + 0.04, line,
					{ size = "*0.94", color = C.muted, w = width, h = 0.56 }))
				ry = ry + 0.72
			end
		end
		return ry
	end

	local function draw_chips(btn_list, ry)
		-- btn_list: { {id, text, active} ... }
		local col = 0
		local rows = {}
		local cur_row = {}
		for _, it in ipairs(btn_list) do
			local w = lp_btn_width(it[2], 2.30, 0.96)
			if col > 0 and col + w > content_w - 0.1 then
				rows[#rows + 1] = cur_row
				cur_row = {}
				col = 0
			end
			cur_row[#cur_row + 1] = { it[1], it[2], it[3], w, col }
			col = col + w + 0.16
		end
		if #cur_row > 0 then
			rows[#rows + 1] = cur_row
		end
		for _, r in ipairs(rows) do
			for _, it in ipairs(r) do
				add(lp.btn_style(it[1], it[3] and "primary" or "ghost", ";font_size=*0.96"))
				add("button[" .. lp.rect(it[5], ry, it[4], btn_h) .. ";" ..
					it[1] .. ";" .. lp_esc(it[2]) .. "]")
			end
			ry = ry + btn_h + 0.14
		end
		return ry
	end

	for _, item in ipairs(model.items) do
		local kind = item.kind
		if kind == "heading" then
			cy = cy + 0.30
			add(lp.label(0.0, cy, item.text,
				{ size = "*1.16", bold = true, color = C.title, w = content_w, h = 0.62 }))
			cy = cy + 0.72
			add(lp.line(0.0, cy, content_w, C.line))
			cy = cy + 0.36
		elseif kind == "note" then
			cy = add_text_block(fs, cy, item.text, 0.96, C.body or C.muted, content_w, false)
			cy = cy + 0.22
		elseif kind == "button" then
			if item.desc and item.desc ~= "" then
				cy = add_text_block(fs, cy, item.desc, 1.00, C.body or C.muted, content_w, false)
				cy = cy + 0.10
			end
			local bw = lp_btn_width(item.label, 3.4, 1.04)
			local bname = item.action == "touch_layout" and "lp_touch_edit" or item.name
			add(lp.btn_style(bname, item.primary and "primary" or "ghost", ";font_size=*1.04"))
			add("button[" .. lp.rect(0.0, cy, bw, 1.24) .. ";" .. bname .. ";" ..
				lp_esc(item.label) .. "]")
			cy = cy + 1.24 + 0.34
		elseif kind == "view_range" then
			local start_y = cy
			local label_lines = lp_wrap(item.label, text_w, 1.12)
			local ty = cy + 0.06
			for _, line in ipairs(label_lines) do
				add(lp.label(0.0, ty, line,
					{ size = "*1.12", bold = true, color = C.title, w = text_w, h = 0.62 }))
				ty = ty + 0.82
			end
			if item.desc and item.desc ~= "" then
				ty = add_text_block(fs, ty + 0.02, item.desc, 0.94, C.muted, text_w, false)
			end
			local ctrl_y = start_y + 0.08
			add(lp.btn_style("lp_view_minus", "ghost", ";font_size=*1.05"))
			add("button[" .. lp.rect(ctrl_x, ctrl_y, 0.95, btn_h) .. ";lp_view_minus;-]")
			add(lp.btn_style("lp_view_plus", "ghost", ";font_size=*1.05"))
			add("button[" .. lp.rect(ctrl_x + CTRL_W - 0.95, ctrl_y, 0.95, btn_h) ..
				";lp_view_plus;+]")
			add(lp.label(ctrl_x + 0.95, ctrl_y + 0.26, tostring(item.value),
				{ size = "*1.12", bold = true, color = C.title, align = "center",
					w = CTRL_W - 1.90, h = 0.60 }))
			cy = math.max(ty, ctrl_y + btn_h + 0.10) + 0.30
			add_row_line()
		elseif kind == "choices" then
			cy = cy + 0.06
			add(lp.label(0.0, cy, item.label,
				{ size = "*1.06", bold = true, color = C.title, w = content_w, h = 0.62 }))
			cy = cy + 0.82
			local list = {}
			for k, o in ipairs(item.options) do
				local prefix
				if item.action == "touch_size" then
					prefix = "lp_touch_size_"
				elseif item.action == "touch_opacity" then
					prefix = "lp_touch_opacity_"
				else
					prefix = "lp_ui_scale_"
				end
				list[#list + 1] = { prefix .. k, o.label, o.active }
			end
			cy = draw_chips(list, cy)
			if item.note and item.note ~= "" then
				cy = cy + 0.04
				cy = add_text_block(fs, cy, item.note, 0.90, C.faint, content_w, false)
			end
			cy = cy + 0.22
			add_row_line()
		elseif kind == "language" then
			cy = cy + 0.06
			cy = add_text_block(fs, cy, item.intro, 1.00, C.body or C.muted, content_w, false)
			cy = cy + 0.12
			local grid = {}
			local sys_opt = nil
			for k, o in ipairs(item.options) do
				if o.value == "" then
					sys_opt = { k, o }
				else
					grid[#grid + 1] = { k, o }
				end
			end
			if sys_opt then
				add(lp.btn_style("lp_lang_" .. sys_opt[1],
					sys_opt[2].active and "primary" or "ghost", ";font_size=*1.02"))
				add("button[" .. lp.rect(0.0, cy, content_w, 1.18) .. ";lp_lang_" ..
					sys_opt[1] .. ";" .. lp_esc(sys_opt[2].label) .. "]")
				cy = cy + 1.18 + 0.18
			end
			local cols = content_w >= 12.0 and 3 or 2
			local gap = 0.16
			local bw = (content_w - (cols - 1) * gap) / cols
			local col = 0
			for _, g in ipairs(grid) do
				local k, o = g[1], g[2]
				local bx = col * (bw + gap)
				add(lp.btn_style("lp_lang_" .. k, o.active and "primary" or "ghost",
					";font_size=*0.90"))
				add("button[" .. lp.rect(bx, cy, bw, 1.10) .. ";lp_lang_" .. k .. ";" ..
					lp_esc(o.label) .. "]")
				col = col + 1
				if col >= cols then
					col = 0
					cy = cy + 1.10 + 0.12
				end
			end
			if col > 0 then
				cy = cy + 1.10 + 0.12
			end
			cy = cy + 0.02
			cy = add_text_block(fs, cy, item.note, 0.90, C.faint, content_w, false)
			cy = cy + 0.22
			add_row_line()
		elseif kind == "logins" then
			cy = cy + 0.06
			cy = add_text_block(fs, cy, item.intro, 1.00, C.body or C.muted, content_w, false)
			cy = cy + 0.12
			local tog_w = math.min(content_w, 12.0)
			add(lp.btn_style("lp_remember_toggle",
				item.remember and "primary" or "ghost", ";font_size=*1.02"))
			add("button[" .. lp.rect(0.0, cy, tog_w, 1.18) .. ";lp_remember_toggle;" ..
				lp_esc(item.toggle_label) .. "]")
			cy = cy + 1.18 + 0.26
			if not item.available then
				cy = add_text_block(fs, cy, item.unavailable_text, 0.98, C.muted, content_w, false)
				cy = cy + 0.22
			elseif #item.entries == 0 then
				cy = add_text_block(fs, cy, item.empty_text, 0.98, C.muted, content_w, false)
				cy = cy + 0.22
			else
				local del_w = math.min(2.6, content_w * 0.26)
				for _, e in ipairs(item.entries) do
					local entry_h = e.pending and 3.5 or 1.85
					add(lp.bg(0.0, cy, content_w, entry_h, "dark"))
					add(lp.label(0.24, cy + 0.18, e.address .. ":" .. tostring(e.port),
						{ size = "*1.06", bold = true, color = C.title }))
					local sub = e.name ~= "" and e.name or "-"
					if e.accounts and e.accounts > 1 then
						sub = sub .. "  (" .. tostring(e.accounts) .. " " ..
							fgettext("accounts") .. ")"
					end
					add(lp.label(0.24, cy + 0.78, sub, { size = "*0.92", color = C.muted }))
					if e.pending then
						add(lp.label(0.24, cy + 1.42, item.confirm_text,
							{ size = "*1.00", color = C.title }))
						local btn_w = math.min(2.7, (content_w - 0.48) / 2)
						local yes_x = content_w - 0.24 - btn_w
						local no_x = yes_x - btn_w - 0.18
						add(lp.btn_style("lp_login_del_no", "ghost", ";font_size=*0.98"))
						add("button[" .. lp.rect(no_x, cy + 2.00, btn_w, 1.02) ..
							";lp_login_del_no;" .. lp_esc(item.cancel_label) .. "]")
						add(lp.btn_style("lp_login_del_yes", "primary", ";font_size=*0.98"))
						add("button[" .. lp.rect(yes_x, cy + 2.00, btn_w, 1.02) ..
							";lp_login_del_yes;" .. lp_esc(item.delete_label) .. "]")
					else
						add(lp.btn_style("lp_login_del_" .. e.idx, "ghost", ";font_size=*0.98"))
						add("button[" .. lp.rect(content_w - 0.24 - del_w, cy + 0.36, del_w, 1.02) ..
							";lp_login_del_" .. e.idx .. ";" .. lp_esc(item.delete_label) .. "]")
					end
					cy = cy + entry_h + 0.16
				end
			end
			cy = cy + 0.10
			add_row_line()
		elseif kind == "setting" then
			local ctype = item.type
			if ctype == "flags" then
				cy = cy + 0.14
				local ty = row_label_desc(item.label, item.desc, cy, content_w)
				cy = ty + 0.14
				local list = {}
				for _, p in ipairs(item.possible or {}) do
					list[#list + 1] = {
						"lp_flag_" .. item.name .. "_" .. p.name, p.label, p.on,
					}
				end
				cy = draw_chips(list, cy)
				if core.settings:has(item.name) then
					lp_reset(item.idx, content_w - RESET_SZ, cy + 0.06)
					cy = cy + RESET_SZ + 0.12
				end
				cy = cy + 0.16
				add_row_line()
			else
				local label_lines = lp_wrap(item.label, text_w, 1.12)
				local desc_lines = (item.desc and item.desc ~= "") and
					lp_wrap(item.desc, text_w, 0.94) or {}
				local text_h = #label_lines * 0.82 + #desc_lines * 0.72 + 0.10
				local row_h = math.max(btn_h, text_h) + 0.34
				local ty = cy + 0.17
				for _, line in ipairs(label_lines) do
					add(lp.label(0.0, ty, line,
						{ size = "*1.12", bold = true, color = C.title, w = text_w, h = 0.62 }))
					ty = ty + 0.82
				end
				if #desc_lines > 0 then
					ty = ty + 0.02
					for _, line in ipairs(desc_lines) do
						add(lp.label(0.0, ty, line,
							{ size = "*0.94", color = C.muted, w = text_w, h = 0.56 }))
						ty = ty + 0.72
					end
				end
				local ctrl_y = cy + (row_h - btn_h) / 2
				local reset_y = cy + (row_h - RESET_SZ) / 2
				if ctype == "bool" then
					local bname = "lp_bool_" .. item.name
					add(lp.btn_style(bname, item.value and "primary" or "ghost",
						";font_size=*1.04"))
					local bw = math.min(2.3, CTRL_W)
					add("button[" .. lp.rect(ctrl_x + CTRL_W - bw, ctrl_y, bw, btn_h) .. ";" ..
						bname .. ";" .. lp_esc(item.value and fgettext("Enabled") or
							fgettext("Disabled")) .. "]")
					if core.settings:has(item.name) then
						lp_reset(item.idx, reset_x, reset_y)
					end
				elseif ctype == "enum" then
					local vals = item.values or {}
					local sel = vals[item.selected or 1] or { label = "" }
					add(lp.btn_style("lp_enum_prev_" .. item.name, "ghost", ";font_size=*1.06"))
					add("button[" .. lp.rect(ctrl_x, ctrl_y, 0.92, btn_h) .. ";lp_enum_prev_" ..
						item.name .. ";<]")
					add(lp.btn_style("lp_enum_next_" .. item.name, "ghost", ";font_size=*1.06"))
					add("button[" .. lp.rect(ctrl_x + CTRL_W - 0.92, ctrl_y, 0.92, btn_h) ..
						";lp_enum_next_" .. item.name .. ";>]")
					add(lp.label(ctrl_x + 0.92, ctrl_y + 0.26, sel.label,
						{ size = "*1.00", bold = true, color = C.title, align = "center",
							w = CTRL_W - 1.84, h = 0.60 }))
					if core.settings:has(item.name) then
						lp_reset(item.idx, reset_x, reset_y)
					end
				elseif ctype == "int" or ctype == "float" then
					add(lp.btn_style("lp_num_minus_" .. item.name, "ghost", ";font_size=*1.06"))
					add("button[" .. lp.rect(ctrl_x, ctrl_y, 0.88, btn_h) .. ";lp_num_minus_" ..
						item.name .. ";-]")
					add(lp.btn_style("lp_num_plus_" .. item.name, "ghost", ";font_size=*1.06"))
					add("button[" .. lp.rect(ctrl_x + CTRL_W - 0.88, ctrl_y, 0.88, btn_h) ..
						";lp_num_plus_" .. item.name .. ";+]")
					local fw = CTRL_W - 1.76 - 0.16
					local fx = ctrl_x + 0.88 + 0.08
					add(lp_field_style(lp, item.name, 1.02))
					add(lp_field_bg(lp, fx, ctrl_y, fw, btn_h))
					add("field[" .. lp.rect(fx + 0.18, ctrl_y + 0.12, fw - 0.36, btn_h - 0.24) ..
						";" .. item.name .. ";;" .. lp_esc(item.value) .. "]")
					add("field_enter_after_edit[" .. item.name .. ";true]")
					add("field_close_on_enter[" .. item.name .. ";false]")
					if core.settings:has(item.name) then
						lp_reset(item.idx, reset_x, reset_y)
					end
				elseif ctype == "string" or ctype == "path" or ctype == "filepath" then
					if core.settings:has(item.name) then
						lp_reset(item.idx, reset_x, reset_y)
					end
					add(lp_field_style(lp, item.name, 1.00))
					add(lp_field_bg(lp, ctrl_x, ctrl_y, CTRL_W, btn_h))
					add("field[" .. lp.rect(ctrl_x + 0.18, ctrl_y + 0.12, CTRL_W - 0.36, btn_h - 0.24) ..
						";" .. item.name .. ";;" .. lp_esc(item.value) .. "]")
					add("field_enter_after_edit[" .. item.name .. ";true]")
					add("field_close_on_enter[" .. item.name .. ";false]")
				elseif ctype == "v3f" then
					if core.settings:has(item.name) then
						lp_reset(item.idx, reset_x, reset_y)
					end
					local vname = "lp_v3f_" .. item.name
					add(lp_field_style(lp, vname, 1.00))
					add(lp_field_bg(lp, ctrl_x, ctrl_y, CTRL_W, btn_h))
					add("field[" .. lp.rect(ctrl_x + 0.18, ctrl_y + 0.12, CTRL_W - 0.36, btn_h - 0.24) ..
						";" .. vname .. ";;" .. lp_esc(item.value) .. "]")
					add("field_enter_after_edit[" .. vname .. ";true]")
					add("field_close_on_enter[" .. vname .. ";false]")
				elseif ctype == "key" or ctype == "noise_params_2d" or ctype == "noise_params_3d" then
					if ctype == "key" then
						local lines = lp_wrap(item.value, CTRL_W, 0.96)
						local vy = ctrl_y
						for _, line in ipairs(lines) do
							add(lp.label(ctrl_x, vy, line,
								{ size = "*0.96", color = C.body or C.muted, align = "right",
									w = CTRL_W, h = 0.56 }))
							vy = vy + 0.68
						end
						if core.settings:has(item.name) then
							lp_reset(item.idx, reset_x, reset_y)
						end
					else
						add(lp.btn_style("edit_" .. item.name, "ghost", ";font_size=*1.04"))
						local bw = math.min(2.4, CTRL_W)
						add("button[" .. lp.rect(ctrl_x + CTRL_W - bw, ctrl_y, bw, btn_h) ..
							";edit_" .. item.name .. ";" .. lp_esc(fgettext("Edit")) .. "]")
						if core.settings:has(item.name) then
							lp_reset(item.idx, reset_x, reset_y)
						end
					end
				else
					if core.settings:has(item.name) then
						lp_reset(item.idx, reset_x, reset_y)
					end
					local lines = lp_wrap(item.value, CTRL_W, 0.96)
					local vy = ctrl_y
					for _, line in ipairs(lines) do
						add(lp.label(ctrl_x, vy, line,
							{ size = "*0.96", color = C.body or C.muted, align = "right",
								w = CTRL_W, h = 0.56 }))
						vy = vy + 0.68
					end
				end
				cy = cy + row_h
				add_row_line()
			end
		end
	end

	add("scroll_container_end[]")
	if cy > content_h then
		add("scrollbar[" .. lp.rect(rx + content_w + 0.10, content_y, bar_w, content_h) ..
			";vertical;rightscroll;" .. lp.n(dialogdata.rightscroll or 0) .. "]")
	end

	-- Footer: back, advanced and technical toggles.
	local foot_mult = 1.00
	local back_txt = fgettext("Back")
	local adv_txt = fgettext("Advanced settings")
	local tech_txt = fgettext("Technical names")
	local back_w = lp_btn_width(back_txt, 2.40, foot_mult)
	local adv_w = lp_btn_width(adv_txt, 4.20, foot_mult)
	local tech_w = lp_btn_width(tech_txt, 3.80, foot_mult)
	local max_w = W - 2 * m
	if back_w + adv_w + tech_w + 0.48 > max_w then
		foot_mult = 0.90
		back_w = lp_btn_width(back_txt, 2.10, foot_mult)
		adv_w = lp_btn_width(adv_txt, 3.60, foot_mult)
		tech_w = lp_btn_width(tech_txt, 3.20, foot_mult)
	end
	local fmult = string.format("%.2f", foot_mult)
	local fx = m
	add(lp.btn_style("back", "ghost", ";font_size=*" .. fmult))
	add("button[" .. lp.rect(fx, foot_y, back_w, foot_h) .. ";back;" .. lp_esc(back_txt) .. "]")
	fx = fx + back_w + 0.24
	add(lp.btn_style("lp_toggle_advanced", model.advanced and "primary" or "ghost",
		";font_size=*" .. fmult))
	add("button[" .. lp.rect(fx, foot_y, adv_w, foot_h) .. ";lp_toggle_advanced;" ..
		lp_esc(adv_txt) .. "]")
	fx = fx + adv_w + 0.24
	add(lp.btn_style("lp_toggle_technical", model.technical and "primary" or "ghost",
		";font_size=*" .. fmult))
	add("button[" .. lp.rect(fx, foot_y, tech_w, foot_h) .. ";lp_toggle_technical;" ..
		lp_esc(tech_txt) .. "]")
	if fx + tech_w + 4.2 < W - m then
		add(lp.label(W - m - 4.2, foot_y + 0.34, "LuaCraft  -  Luanti 5.18.1",
			{ size = "*0.90", color = C.faint, align = "right", w = 4.2, h = 0.6 }))
	end

	return table.concat(fs, "")
end

local function get_formspec(dialogdata)
	local lp = (INIT == "mainmenu" or INIT == "pause_menu") and
		rawget(_G, "lp_theme") or nil
	if lp then
		return get_formspec_lp(dialogdata, lp)
	end
	return get_formspec_legacy(dialogdata)
end


-- On Android, closing the app via the "Recents screen" won't result in a clean
-- exit, discarding any setting changes made by the user.
-- To avoid that, we write the settings file in more cases on Android.
function write_settings_early()
	if PLATFORM == "Android" then
		core.settings:write()
	end
end

local function regenerate_page_list(dialogdata)
	local suggested_page_id = update_filtered_pages(dialogdata.query)

	dialogdata.components = nil

	if not filtered_page_by_id[dialogdata.page_id] then
		dialogdata.leftscroll = 0
		dialogdata.rightscroll = 0

		dialogdata.page_id = suggested_page_id
	end
end

local function buttonhandler(this, fields)
	local dialogdata = this.data
	dialogdata.leftscroll = core.explode_scrollbar_event(fields.leftscroll).value or dialogdata.leftscroll
	dialogdata.rightscroll = core.explode_scrollbar_event(fields.rightscroll).value or dialogdata.rightscroll
	local query_changed = false
	if fields.search_query ~= nil then
		local new_query = fields.search_query or ""
		if new_query ~= (dialogdata.query or "") then
			query_changed = true
		end
		dialogdata.query = new_query
	end

	local lp = rawget(_G, "lp_theme")

	-- "fields.quit" is for the pause menu env
	if fields.back or fields.quit then
		this:delete()
		return true
	end

	-- LuaCraft: filter as soon as the search text changes and jump to the
	-- best matching page.
	if lp and query_changed then
		dialogdata.pending_login_del = nil
		dialogdata.components = nil
		dialogdata.leftscroll = 0
		dialogdata.rightscroll = 0
		dialogdata.page_id = update_filtered_pages(dialogdata.query or "")
		return true
	end

	local function after_setting_change(comp)
		write_settings_early()
		if comp and comp.setting and comp.setting.name == "touch_controls" then
			-- Changing the "touch_controls" setting may result in a different
			-- page list.
			regenerate_page_list(dialogdata)
		else
			-- Clear components so they regenerate
			dialogdata.components = nil
		end
	end

	if lp then
		-- LuaCraft dialog: toggle buttons, language picker, bool and flag buttons.
		if fields.lp_toggle_advanced then
			core.settings:set_bool("show_advanced",
				not core.settings:get_bool("show_advanced"))
			write_settings_early()
			regenerate_page_list(dialogdata)
			return true
		end
		if fields.lp_toggle_technical then
			core.settings:set_bool("show_technical_names",
				not core.settings:get_bool("show_technical_names"))
			write_settings_early()
			regenerate_page_list(dialogdata)
			return true
		end
		if fields.lp_remember_toggle then
			core.settings:set_bool("lp_remember_passwords",
				not core.settings:get_bool("lp_remember_passwords"))
			write_settings_early()
			return true
		end
		if fields.lp_login_del_no then
			dialogdata.pending_login_del = nil
			return true
		end
		if fields.lp_login_del_yes then
			local pending = dialogdata.pending_login_del
			if pending then
				local mod = rawget(_G, "lp_logins")
				if mod then
					mod.remove(pending.address, pending.port, pending.name)
				end
			end
			dialogdata.pending_login_del = nil
			return true
		end
		for key in pairs(fields) do
			local idx = type(key) == "string" and key:match("^lp_login_del_(%d+)$")
			if idx then
				local mod = rawget(_G, "lp_logins")
				local entries = mod and mod.list() or {}
				local e = entries[tonumber(idx)]
				if e then
					dialogdata.pending_login_del = {
						address = e.address,
						port = e.port,
						name = e.name or "",
					}
				end
				return true
			end
		end
		if fields.lp_view_minus or fields.lp_view_plus then
			local cur = math.floor((tonumber(core.settings:get("viewing_range")) or 200) + 0.5)
			cur = cur + (fields.lp_view_plus and 20 or -20)
			cur = math.max(20, math.min(4000, cur))
			core.settings:set("viewing_range", tostring(cur))
			write_settings_early()
			dialogdata.components = nil
			return true
		end
		if fields.lp_touch_edit then
			if core.show_touchscreen_layout then
				core.show_touchscreen_layout()
			end
			return true
		end
		for _, item in ipairs({
			{ "lp_touch_size_1", 0.85 },
			{ "lp_touch_size_2", 1.0 },
			{ "lp_touch_size_3", 1.2 },
			{ "lp_touch_size_4", 1.4 },
		}) do
			if fields[item[1]] then
				core.settings:set("lp_touch_scale", string.format("%.2f", item[2]))
				write_settings_early()
				dialogdata.components = nil
				return true
			end
		end
		for _, item in ipairs({
			{ "lp_touch_opacity_1", 0.5 },
			{ "lp_touch_opacity_2", 0.75 },
			{ "lp_touch_opacity_3", 1.0 },
		}) do
			if fields[item[1]] then
				core.settings:set("lp_touch_opacity", string.format("%.2f", item[2]))
				write_settings_early()
				dialogdata.components = nil
				return true
			end
		end
		for _, item in ipairs({
			{ "lp_ui_scale_1", 0.85 },
			{ "lp_ui_scale_2", 1.0 },
			{ "lp_ui_scale_3", 1.15 },
			{ "lp_ui_scale_4", 1.3 },
		}) do
			if fields[item[1]] then
				local value = string.format("%.2f", item[2])
				core.settings:set("lp_ui_scale", value)
				core.settings:set("gui_scaling", value)
				write_settings_early()
				dialogdata.components = nil
				return true
			end
		end
		if not dialogdata.components then
			dialogdata.components = filtered_page_by_id[dialogdata.page_id] and
				build_page_components(filtered_page_by_id[dialogdata.page_id]) or {}
		end
		for _, comp in ipairs(dialogdata.components) do
			local setting = comp.setting
			if setting then
				local sname = setting.name
				if fields["lp_enum_prev_" .. sname] or fields["lp_enum_next_" .. sname] then
					local cur = core.settings:get(sname) or setting.default
					local idx = table.indexof(setting.values or {}, cur)
					local n = #(setting.values or {})
					if n > 0 then
						idx = (idx and idx >= 1) and idx or 1
						idx = idx + ((fields["lp_enum_next_" .. sname]) and 1 or -1)
						idx = ((idx - 1) % n) + 1
						core.settings:set(sname, setting.values[idx])
						after_setting_change(comp)
						return true
					end
				end
				if fields["lp_num_minus_" .. sname] or fields["lp_num_plus_" .. sname] then
					local cur = tonumber(core.settings:get(sname) or setting.default) or 0
					local step = lp_step_for(setting)
					cur = cur + ((fields["lp_num_plus_" .. sname]) and step or -step)
					if setting.min then
						cur = math.max(cur, setting.min)
					end
					if setting.max then
						cur = math.min(cur, setting.max)
					end
					local out
					if setting.type == "int" then
						out = tostring(math.floor(cur + 0.5))
					else
						out = string.format("%.2f", cur):gsub("0+$", ""):gsub("%.", ".0")
					end
					core.settings:set(sname, out)
					after_setting_change(comp)
					return true
				end
				local vfield = "lp_v3f_" .. sname
				if fields[vfield] ~= nil and
						(fields.lp_v3f_submit or fields.key_enter_field == vfield) then
					local sx, sy, sz = tostring(fields[vfield]):match(
						"^%s*([^,]+)%s*,%s*([^,]+)%s*,%s*([^,]+)%s*$")
					local x, y, z = tonumber(sx), tonumber(sy), tonumber(sz)
					if x and y and z then
						core.settings:set(sname, vector.new(x, y, z):to_string())
					end
					after_setting_change(comp)
					return true
				end
			end
		end
		local lang = get_setting_info("language")
		if lang then
			for idx, value in ipairs(lang.values) do
				if fields["lp_lang_" .. idx] then
					if value == "" then
						core.settings:remove("language")
					else
						core.settings:set("language", value)
					end
					if core.reload_language then
						core.reload_language(value)
					end
					write_settings_early()
					regenerate_page_list(dialogdata)
					return true
				end
			end
		end
	end

	if fields.show_technical_names ~= nil then
		local value = core.is_yes(fields.show_technical_names)
		core.settings:set_bool("show_technical_names", value)
		write_settings_early()

		return true
	end

	if fields.show_advanced ~= nil then
		local value = core.is_yes(fields.show_advanced)
		core.settings:set_bool("show_advanced", value)
		write_settings_early()
		regenerate_page_list(dialogdata)

		return true
	end

	if fields.search or fields.key_enter_field == "search_query" then
		dialogdata.components = nil
		dialogdata.leftscroll = 0
		dialogdata.rightscroll = 0

		dialogdata.page_id = update_filtered_pages(dialogdata.query or "")

		return true
	end
	if fields.search_clear then
		dialogdata.query = ""
		dialogdata.components = nil
		dialogdata.pending_login_del = nil
		dialogdata.leftscroll = 0
		dialogdata.rightscroll = 0

		dialogdata.page_id = update_filtered_pages("")
		return true
	end

	for _, page in ipairs(all_pages) do
		if fields["page_" .. page.id] then
			dialogdata.page_id = page.id
			dialogdata.components = nil
			dialogdata.pending_login_del = nil
			dialogdata.rightscroll = 0
			return true
		end
	end

	if not dialogdata.components then
		dialogdata.components = filtered_page_by_id[dialogdata.page_id] and
			build_page_components(filtered_page_by_id[dialogdata.page_id]) or {}
	end

	for i, comp in ipairs(dialogdata.components) do
		local setting = comp.setting
		if lp and setting then
			if fields["lp_bool_" .. setting.name] then
				local cur = core.settings:get_bool(setting.name,
					core.is_yes(setting.default))
				core.settings:set_bool(setting.name, not cur)
				after_setting_change(comp)
				return true
			end
			if setting.type == "flags" and setting.possible then
				for _, p in ipairs(setting.possible) do
					if fields["lp_flag_" .. setting.name .. "_" .. p] then
						local state = {}
						for _, q in ipairs(setting.possible) do
							state[q] = false
						end
						local function apply_flags(str)
							for _, raw in ipairs((str or ""):split(",")) do
								local f = raw:trim()
								if f:sub(1, 2) == "no" then
									if state[f:sub(3)] ~= nil then
										state[f:sub(3)] = false
									end
								elseif state[f] ~= nil then
									state[f] = true
								end
							end
						end
						apply_flags(setting.default)
						local curval = core.settings:get(setting.name)
						if curval then
							apply_flags(curval)
						end
						state[p] = not state[p]
						local out = {}
						for _, q in ipairs(setting.possible) do
							out[#out + 1] = state[q] and q or ("no" .. q)
						end
						core.settings:set(setting.name, table.concat(out, ","))
						after_setting_change(comp)
						return true
					end
				end
			end
		end
		if comp.on_submit and comp:on_submit(fields, this) then
			after_setting_change(comp)
			return true
		end
		if comp.setting and fields["reset_" .. i] then
			core.settings:remove(comp.setting.name)
			after_setting_change(comp)
			return true
		end
	end

	return false
end

lp_button_handler = buttonhandler

--------------------------------------------------------------------------------
-- LuaCraft: settings API for the native C++ Settings screen.
--------------------------------------------------------------------------------
lp_settings = {
	data = {},
	parent = nil,
	model = function(arg)
		arg = arg or {}
		if not lp_settings.data.page_id then
			lp_settings.data = { page_id = "", query = "" }
		end
		local opts = {}
		if arg.query ~= nil then
			opts.query = tostring(arg.query)
		end
		if arg.page ~= nil and arg.page ~= "" then
			opts.page = tostring(arg.page)
		end
		return lp_settings_prepare(lp_settings.data, opts)
	end,
	action = function(fields)
		if not lp_settings.data.page_id then
			lp_settings.data = { page_id = "", query = "" }
		end
		local parent = lp_settings.parent
		local this = {
			data = lp_settings.data,
			delete = function() end,
		}
		if parent then
			setmetatable(this, { __index = function(_, k)
				local v = parent[k]
				if type(v) == "function" then
					return function(_, ...) return v(parent, ...) end
				end
				return v
			end })
		end
		local handled = lp_button_handler(this, fields or {})
		return { handled = handled and true or false }
	end,
}


local function eventhandler(event)
	if event == "DialogShow" then
		-- Don't show the header image behind the dialog.
		mm_game_theme.set_engine(true)
		return true
	end
	if event == "FullscreenChange" then
		-- Refresh the formspec to keep the fullscreen checkbox up to date.
		ui.update()
		return true
	end

	return false
end


if INIT == "mainmenu" then
	function create_settings_dlg(page_id)
		load()
		local dlg = dialog_create("dlg_settings", get_formspec, buttonhandler, eventhandler)

		dlg.data.page_id = page_id or update_filtered_pages("")

		return dlg
	end

else
	assert(INIT == "pause_menu")

	local dialog

	core.register_on_formspec_input(function(formname, fields)
		if dialog and formname == "__builtin:settings" then
			-- buttonhandler returning true means we should update the formspec.
			-- dialog is re-checked since the buttonhandler may have closed it.
			if buttonhandler(dialog, fields) and dialog then
				core.show_formspec("__builtin:settings", get_formspec(dialog.data))
			end
			return true
		end
	end)

	core.open_settings = function()
		load()
		dialog = {}
		dialog.data = {}
		dialog.data.page_id = update_filtered_pages("")
		dialog.delete = function()
			dialog = nil
			-- only needed for the "fields.back" case, in the "fields.quit"
			-- case it's a no-op
			core.show_formspec("__builtin:settings", "")
		end

		core.show_formspec("__builtin:settings", get_formspec(dialog.data))
	end
end
