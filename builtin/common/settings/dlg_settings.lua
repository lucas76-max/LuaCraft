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
				query_text = "in-game en jeu quick settings viewing range distance de vue sensitivity sensibilite debug fps autojump double tap",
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
				query_text = "touch controls commandes tactiles layout disposition button size taille boutons opacity transparence joystick touchscreen tactile",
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

local function lp_desc_lines(setting, text_w)
	if not setting.comment or setting.comment == "" then
		return {}
	end
	return lp_wrap(fgettext(setting.comment), text_w, 1.0)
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

local function lp_reset_button(lp, idx, comp, x, y, size)
	if not comp.setting then
		return ""
	end
	size = size or 1.30
	local default = lp_default_text(comp.setting)
	local tip = default and
			fgettext("Reset setting to default: $1", tostring(default)) or
			fgettext("Reset setting to default")
	return lp.icon_button_style("reset_" .. idx, 2) ..
		"image_button[" .. lp.rect(x, y, size, size) .. ";" ..
		lp.tex("settings_reset.png") .. ";reset_" .. idx .. ";]" ..
		"tooltip[reset_" .. idx .. ";" .. lp_esc(tip) .. "]"
end

local function get_formspec_lp(dialogdata, lp)
	local page_id = dialogdata.page_id or "accessibility"
	local page = filtered_page_by_id[page_id]
	local query = dialogdata.query or ""
	local show_technical = core.settings:get_bool("show_technical_names")
	local show_advanced = core.settings:get_bool("show_advanced")
	local C = lp.C

	-- Layout: use the whole screen. max_formspec_size is in formspec units.
	local win = core.get_window_info and core.get_window_info() or nil
	local maxw = (win and win.max_formspec_size and win.max_formspec_size.x) or lp.W
	local maxh = (win and win.max_formspec_size and win.max_formspec_size.y) or lp.H
	local pad = 0.03
	local W = maxw * (1 - 2 * pad)
	local H = maxh * (1 - 2 * pad)
	local m = 0.32
	local GAP = 0.30
	local BTN_H = 1.50

	local fs = {
		"formspec_version[6]",
		"size[" .. lp.n(W) .. "," .. lp.n(H) .. "]",
		"anchor[0.5,0.5]",
		"padding[" .. lp.n(pad) .. "," .. lp.n(pad) .. "]",
		lp.dialog_body(W, H),
		"style_type[button_key;bgimg=" .. lp.tex("lp_btn_ghost.png") ..
			";bgimg_hovered=" .. lp.tex("lp_btn_ghost_hover.png") ..
			";bgimg_pressed=" .. lp.tex("lp_btn_ghost_pressed.png") ..
			";bgimg_middle=10;textcolor=#D6D6D6;border=false;font_size=*1.15]",
	}
	local function add(...)
		for i = 1, select("#", ...) do
			local v = select(i, ...)
			if v and v ~= "" then
				fs[#fs + 1] = v
			end
		end
	end

	-- Header: title and search.
	add(lp.label(m, m + 0.02, fgettext("Settings"),
		{ size = "*2.10", bold = true, color = C.title }))
	local icon_sz = 1.55
	local clear_x = W - m - icon_sz
	local search_x = clear_x - icon_sz - 0.10
	local search_w = math.min(11.0, W * 0.36)
	local field_x = search_x - 0.20 - search_w
	local hy = m + 0.02
	add(lp.icon_button("search", search_x, hy, icon_sz, "search.png", fgettext("Search")))
	add(lp.icon_button("search_clear", clear_x, hy, icon_sz, "clear.png", fgettext("Clear")))
	add(lp_field_style(lp, "search_query", 1.18))
	add(lp_field_bg(lp, field_x, hy, search_w, icon_sz))
	add("field[" .. lp.rect(field_x + 0.22, hy + 0.14, search_w - 0.44, icon_sz - 0.28) ..
		";search_query;;" .. lp_esc(query) .. "]")
	add("field_enter_after_edit[search_query;true]")
	add("field_close_on_enter[search_query;false]")

	-- Body area between header and footer.
	local foot_y = H - m - BTN_H
	local body_top = m + 1.86
	local body_h = foot_y - 0.28 - body_top
	if body_h < 2.0 then
		body_h = 2.0
	end
	local bar_w = 0.24

	-- Left column: page list.
	local side_w = math.min(9.4, math.max(6.1, W * 0.30))
	add(lp.bg(m, body_top, side_w, body_h, "card"))
	local sb_x = m + 0.14
	local sb_y = body_top + 0.14
	local sb_h = body_h - 0.28
	local sb_w = side_w - 0.40
	local page_btn_w = side_w - 0.44
	local sb_fs = (side_w < 7.6) and "*0.86" or "*1.02"
	local left_items = {}
	local ly = 0.06
	local last_section = nil
	for _, other_page in ipairs(filtered_pages) do
		if other_page.section ~= last_section then
			if last_section ~= nil or other_page.section ~= nil then
				left_items[#left_items + 1] = lp.micro(0.16, ly + 0.08,
					fgettext(other_page.section or "General"), { size = "*0.88" })
				ly = ly + 0.86
			end
			last_section = other_page.section
		end
		local active = other_page.id == page_id
		left_items[#left_items + 1] = lp.btn_style("page_" .. other_page.id,
			active and "primary" or "ghost", ";font_size=" .. sb_fs)
		left_items[#left_items + 1] = "button[" .. lp.rect(0.16, ly, page_btn_w, BTN_H) ..
			";page_" .. other_page.id .. ";" .. lp_esc(fgettext(other_page.title)) .. "]"
		ly = ly + BTN_H + 0.12
	end
	if #filtered_pages == 0 then
		left_items[#left_items + 1] = lp.label(0.20, ly + 0.10, fgettext("No results"),
			{ size = "*1.05", color = C.muted })
		ly = ly + 1.0
	end
	add("scroll_container[" .. lp.rect(sb_x, sb_y, sb_w, sb_h) .. ";leftscroll;vertical;0.10;0]")
	for _, s in ipairs(left_items) do
		add(s)
	end
	add("scroll_container_end[]")
	if ly > sb_h - 0.04 then
		add("scrollbar[" .. lp.rect(m + side_w - 0.42, sb_y, bar_w, sb_h) ..
			";vertical;leftscroll;" .. lp.n(dialogdata.leftscroll or 0) .. "]")
	end

	-- Right column: current page.
	local cx = m + side_w + GAP
	local cw = W - m - cx
	add(lp.bg(cx, body_top, cw, body_h, "card"))
	local rx = cx + 0.38
	local title_w = cw - 0.76
	local title = page and fgettext(page.title) or fgettext("No results")
	local title_lines = lp_wrap(title, title_w, 2.0)
	local ty = body_top + 0.20
	for _, line in ipairs(title_lines) do
		add(lp.label(rx, ty, line, { size = "*2.00", bold = true, color = C.title }))
		ty = ty + 1.45
	end
	local sep_y = ty + 0.12
	add(lp.line(rx, sep_y, title_w))
	local content_y = sep_y + 0.22
	local content_h = (body_top + body_h - 0.24) - content_y
	local content_w = cw - 0.76 - bar_w - 0.10
	add("scroll_container[" .. lp.rect(rx, content_y, content_w, content_h) ..
		";rightscroll;vertical;0.10;0.10]")

	if not dialogdata.components then
		dialogdata.components = page and build_page_components(page) or {}
	end

	local comps = dialogdata.components
	local card_w = content_w
	local cpad = 0.30
	local reset_sz = 1.35
	local ctrl_w = math.min(8.6, math.max(4.2, card_w * 0.36))
	local reset_x = card_w - cpad - reset_sz
	local ctrl_x = reset_x - 0.28 - ctrl_w
	local text_w = ctrl_x - cpad - 0.30
	local cy = 0.0

	local function lp_add_card(parts, ry)
		local card_h = ry + 0.14
		add(lp.bg(0, cy, card_w, card_h, "dark"))
		for _, p in ipairs(parts) do
			add(p)
		end
		cy = cy + card_h + 0.16
	end

	local function lp_add_note(parts, ry, text, inner_w, color)
		for _, line in ipairs(lp_wrap(fgettext(text), inner_w, 1.0)) do
			parts[#parts + 1] = lp.label(cpad, cy + ry, line,
				{ size = "*1.0", color = color or C.muted })
			ry = ry + 0.80
		end
		return ry
	end

	local function lp_add_choice_row(parts, ry, items, inner_w)
		local n = #items
		local gap = 0.14
		local bw = (inner_w - gap * (n - 1)) / n
		local bh = 1.30
		for k, item in ipairs(items) do
			local bx = cpad + (k - 1) * (bw + gap)
			parts[#parts + 1] = lp.btn_style(item[1],
				item[3] and "primary" or "ghost", ";font_size=*0.95")
			parts[#parts + 1] = "button[" ..
				lp.rect(bx, cy + ry, bw, bh) .. ";" .. item[1] .. ";" ..
				lp_esc(item[2]) .. "]"
		end
		return ry + bh
	end

	for i, comp in ipairs(comps) do
		local setting = comp.setting
		local ctype = setting and setting.type or nil

		if comp.id == "__language" then
			-- Language picker: system language on its own row, then a grid.
			local lang = get_setting_info("language")
			local labels = (lang and lang.option_labels) or {}
			local current = core.settings:get("language") or ""
			local inner_w = card_w - 2 * cpad
			local intro = lp_wrap(fgettext("Choose the interface language."), inner_w, 1.05)
			local parts = {}
			local ry = 0.26
			for _, line in ipairs(intro) do
				parts[#parts + 1] = lp.label(cpad, cy + ry, line, { size = "*1.05", color = C.muted })
				ry = ry + 0.82
			end
			ry = ry + 0.16
			local values = (lang and lang.values) or {}
			local grid_values = {}
			for idx, value in ipairs(values) do
				local name = labels[value]
				if value == "" then
					name = fgettext("(Use system language)")
				end
				name = name or value
				if value == "" then
					local active = value == current
					parts[#parts + 1] = lp.btn_style("lp_lang_" .. idx,
						active and "primary" or "ghost", ";font_size=*1.05")
					parts[#parts + 1] = "button[" .. lp.rect(cpad, cy + ry, inner_w, 1.42) ..
						";lp_lang_" .. idx .. ";" .. lp_esc(name) .. "]"
					ry = ry + 1.42 + 0.18
				else
					grid_values[#grid_values + 1] = { idx = idx, value = value, name = name }
				end
			end
			local cols = math.floor(inner_w / 8.8)
			if cols < 1 then
				cols = 1
			elseif cols > 2 then
				cols = 2
			end
			local gap = 0.16
			local bw = (inner_w - (cols - 1) * gap) / cols
			local bh = 1.36
			local col = 0
			for _, item in ipairs(grid_values) do
				local bx = cpad + col * (bw + gap)
				local active = item.value == current
				parts[#parts + 1] = lp.btn_style("lp_lang_" .. item.idx,
					active and "primary" or "ghost", ";font_size=*0.95")
				parts[#parts + 1] = "button[" .. lp.rect(bx, cy + ry, bw, bh) ..
					";lp_lang_" .. item.idx .. ";" .. lp_esc(item.name) .. "]"
				col = col + 1
				if col >= cols then
					col = 0
					ry = ry + bh + 0.12
				end
			end
			if col > 0 then
				ry = ry + bh + 0.12
			end
			local note = lp_wrap(fgettext("The language is applied immediately."), inner_w, 0.95)
			ry = ry + 0.04
			for _, line in ipairs(note) do
				parts[#parts + 1] = lp.label(cpad, cy + ry, line, { size = "*0.95", color = C.faint })
				ry = ry + 0.72
			end
			local card_h = ry + 0.14
			add(lp.bg(0, cy, card_w, card_h, "dark"))
			for _, p in ipairs(parts) do
				add(p)
			end
			cy = cy + card_h + 0.16

				elseif comp.id == "__logins" then
			local inner_w = card_w - 2 * cpad
			local parts = {}
			local ry = 0.26
			local remember = core.settings:get_bool("lp_remember_passwords")
			local intro = lp_wrap(fgettext(
				"Passwords are saved encrypted on this device when you tap Join with 'Remember password' on."),
				inner_w, 1.0)
			for _, line in ipairs(intro) do
				parts[#parts + 1] = lp.label(cpad, cy + ry, line, { size = "*1.0", color = C.muted })
				ry = ry + 0.80
			end
			ry = ry + 0.10
			local toggle_w = math.min(inner_w, 11.0)
			parts[#parts + 1] = lp.btn_style("lp_remember_toggle",
				remember and "primary" or "ghost", ";font_size=*1.12")
			parts[#parts + 1] = "button[" .. lp.rect(cpad, cy + ry, toggle_w, 1.45) ..
				";lp_remember_toggle;" .. lp_esc(fgettext("Remember passwords") .. ": " ..
				(remember and fgettext("ON") or fgettext("OFF"))) .. "]"
			ry = ry + 1.45 + 0.26
			local mod = rawget(_G, "lp_logins")
			if not (mod and mod.available()) then
				local msg = lp_wrap(fgettext("Password saving is not available on this device."),
					inner_w, 1.0)
				for _, line in ipairs(msg) do
					parts[#parts + 1] = lp.label(cpad, cy + ry, line,
						{ size = "*1.0", color = C.muted })
					ry = ry + 0.80
				end
			else
				local entries = mod.list()
				if #entries == 0 then
					local msg = lp_wrap(fgettext("No saved server."), inner_w, 1.0)
					for _, line in ipairs(msg) do
						parts[#parts + 1] = lp.label(cpad, cy + ry, line,
							{ size = "*1.0", color = C.muted })
						ry = ry + 0.80
					end
				else
					local pending = dialogdata.pending_login_del
					local entry_h = 1.34
					local pending_h = 2.52
					local del_w = math.min(2.6, inner_w * 0.28)
					for idx, e in ipairs(entries) do
						local is_pending = pending and pending.address == e.address and
							tonumber(pending.port) == tonumber(e.port) and
							(pending.name or "") == (e.name or "")
						local row_h = is_pending and pending_h or entry_h
						parts[#parts + 1] = lp.bg(0.10, cy + ry, card_w - 0.20,
							row_h, "card")
						parts[#parts + 1] = lp.label(cpad, cy + ry + 0.16,
							e.address .. ":" .. tostring(e.port),
							{ size = "*1.08", bold = true, color = C.title })
						parts[#parts + 1] = lp.label(cpad, cy + ry + 0.72,
							(e.name ~= "" and e.name or "-"),
							{ size = "*0.95", color = C.muted })
						if is_pending then
							parts[#parts + 1] = lp.label(cpad, cy + ry + 1.16,
								fgettext("Delete this saved login?"),
								{ size = "*1.00", color = C.title })
							local btn_w = math.min(2.7, (inner_w - 0.18) / 2)
							local btn_y = cy + ry + 1.56
							local yes_x = card_w - cpad - btn_w
							local no_x = yes_x - btn_w - 0.18
							parts[#parts + 1] = lp.btn_style("lp_login_del_no",
								"ghost", ";font_size=*1.0")
							parts[#parts + 1] = "button[" ..
								lp.rect(no_x, btn_y, btn_w, 0.92) ..
								";lp_login_del_no;" .. lp_esc(fgettext("Cancel")) .. "]"
							parts[#parts + 1] = lp.btn_style("lp_login_del_yes",
								"primary", ";font_size=*1.0")
							parts[#parts + 1] = "button[" ..
								lp.rect(yes_x, btn_y, btn_w, 0.92) ..
								";lp_login_del_yes;" .. lp_esc(fgettext("Delete")) .. "]"
						else
							parts[#parts + 1] = lp.btn_style("lp_login_del_" .. idx,
								"ghost", ";font_size=*1.0")
							parts[#parts + 1] = "button[" ..
								lp.rect(card_w - cpad - del_w, cy + ry + 0.15, del_w, 1.04) ..
									";lp_login_del_" .. idx .. ";" .. lp_esc(fgettext("Delete")) .. "]"
						end
						ry = ry + row_h + 0.14
					end
				end
			end
			local card_h = ry + 0.14
			add(lp.bg(0, cy, card_w, card_h, "dark"))
			for _, p in ipairs(parts) do
				add(p)
			end
			cy = cy + card_h + 0.16

		elseif comp.id == "__ingame" then
			local inner_w = card_w - 2 * cpad
			local parts = {}
			local ry = 0.24
			local vr = math.floor((tonumber(core.settings:get("viewing_range")) or 200) + 0.5)
			vr = math.max(20, math.min(4000, vr))
			parts[#parts + 1] = lp.label(cpad, cy + ry, fgettext("Quick settings"),
				{ size = "*1.15", bold = true, color = C.title })
			ry = ry + 0.66
			parts[#parts + 1] = lp.label(cpad, cy + ry,
				fgettext("Viewing range") .. ": " .. tostring(vr),
				{ size = "*1.05", color = C.muted })
			ry = ry + 0.66
			local bw = math.min(5.2, (inner_w - 0.18) / 2)
			parts[#parts + 1] = lp.btn_style("lp_view_minus", "ghost", ";font_size=*1.05")
			parts[#parts + 1] = "button[" .. lp.rect(cpad, cy + ry, bw, 1.22) ..
				";lp_view_minus;" .. lp_esc(fgettext("Viewing range") .. " -") .. "]"
			parts[#parts + 1] = lp.btn_style("lp_view_plus", "ghost", ";font_size=*1.05")
			parts[#parts + 1] = "button[" .. lp.rect(cpad + bw + 0.18, cy + ry, bw, 1.22) ..
				";lp_view_plus;" .. lp_esc(fgettext("Viewing range") .. " +") .. "]"
			ry = ry + 1.22 + 0.18
			ry = lp_add_note(parts, ry, "These settings apply in game.", inner_w, C.faint)
			lp_add_card(parts, ry)

		elseif comp.id == "__touch" then
			local inner_w = card_w - 2 * cpad
			local parts = {}
			local ry = 0.24
			ry = lp_add_note(parts, ry,
				"Customize the touch controls: layout, button size and opacity.",
				inner_w, C.title)
			ry = ry + 0.12
			local edit_w = math.min(inner_w, 13.0)
			parts[#parts + 1] = lp.btn_style("lp_touch_edit", "primary", ";font_size=*1.08")
			parts[#parts + 1] = "button[" .. lp.rect(cpad, cy + ry, edit_w, 1.42) ..
				";lp_touch_edit;" .. lp_esc(fgettext("Edit touch layout")) .. "]"
			ry = ry + 1.42 + 0.24

			local scale = tonumber(core.settings:get("lp_touch_scale")) or 1.0
			parts[#parts + 1] = lp.label(cpad, cy + ry, fgettext("Button size"),
				{ size = "*1.05", color = C.muted })
			ry = ry + 0.58
			local size_items = {
				{ "lp_touch_size_1", fgettext("Small"), math.abs(scale - 0.85) < 0.03 },
				{ "lp_touch_size_2", fgettext("Normal"), math.abs(scale - 1.0) < 0.03 },
				{ "lp_touch_size_3", fgettext("Large"), math.abs(scale - 1.2) < 0.03 },
				{ "lp_touch_size_4", fgettext("Very large"), math.abs(scale - 1.4) < 0.03 },
			}
			ry = lp_add_choice_row(parts, ry, size_items, inner_w) + 0.24

			local opacity = tonumber(core.settings:get("lp_touch_opacity")) or 1.0
			parts[#parts + 1] = lp.label(cpad, cy + ry, fgettext("Button opacity"),
				{ size = "*1.05", color = C.muted })
			ry = ry + 0.58
			local opacity_items = {
				{ "lp_touch_opacity_1", "50 %", math.abs(opacity - 0.5) < 0.03 },
				{ "lp_touch_opacity_2", "75 %", math.abs(opacity - 0.75) < 0.03 },
				{ "lp_touch_opacity_3", "100 %", math.abs(opacity - 1.0) < 0.03 },
			}
			ry = lp_add_choice_row(parts, ry, opacity_items, inner_w) + 0.16
			ry = lp_add_note(parts, ry,
				"Changes apply immediately in game.", inner_w, C.faint)
			lp_add_card(parts, ry)

		elseif comp.id == "__gamepad" then
			local inner_w = card_w - 2 * cpad
			local parts = {}
			local ry = 0.24
			ry = lp_add_note(parts, ry,
				"Bluetooth and USB gamepads are supported. In game: left stick moves, right stick looks, A jumps, B sneaks, X uses Aux1, Y opens the inventory, Start opens the pause menu, Back toggles the minimap, LB/RB change the hotbar slot, triggers dig and place. In the native menu and pause menu: D-pad navigates, A confirms, B goes back.",
				inner_w, C.muted)
			ry = ry + 0.10
			ry = lp_add_note(parts, ry,
				"Connect the gamepad in the Bluetooth settings of the device, then start LuaCraft.",
				inner_w, C.faint)
			lp_add_card(parts, ry)

		elseif comp.id == "__interface" then
			local inner_w = card_w - 2 * cpad
			local parts = {}
			local ry = 0.24
			ry = lp_add_note(parts, ry,
				"Choose the interface size. It applies to the native menu, pause menu, loading screen and Lua interfaces.",
				inner_w, C.title)
			ry = ry + 0.16
			local cur = tonumber(core.settings:get("lp_ui_scale")) or 1.0
			parts[#parts + 1] = lp.label(cpad, cy + ry,
				fgettext("Interface scale") .. ": " .. tostring(cur),
				{ size = "*1.05", color = C.muted })
			ry = ry + 0.62
			local scale_items = {
				{ "lp_ui_scale_1", fgettext("Small"), math.abs(cur - 0.85) < 0.03 },
				{ "lp_ui_scale_2", fgettext("Normal"), math.abs(cur - 1.0) < 0.03 },
				{ "lp_ui_scale_3", fgettext("Large"), math.abs(cur - 1.15) < 0.03 },
				{ "lp_ui_scale_4", fgettext("Very large"), math.abs(cur - 1.3) < 0.03 },
			}
			ry = lp_add_choice_row(parts, ry, scale_items, inner_w) + 0.16
			lp_add_card(parts, ry)

		elseif setting == nil then
			local inner_w = card_w - 2 * cpad
			local cfs, used_h = comp:get_formspec(inner_w)
			used_h = used_h or 0.4
			local extra = comp.on_submit and 0.60 or 0.50
			local factor = comp.on_submit and 1.15 or 1.30
			local card_h = math.max(used_h * factor, 0.8) + extra
			add(lp.bg(0, cy, card_w, card_h, "dark"))
			add("container[" .. lp.n(cpad) .. "," .. lp.n(cy + 0.28) .. "]")
			if comp.on_submit then
				add("style_type[button;font_size=*1.12]")
			end
			add(cfs)
			add("container_end[]")
			cy = cy + card_h + 0.16

		else
			local sname = setting.name
			local label = lp_get_label(setting)
			local value = core.settings:get(sname)
			local is_bool = ctype == "bool"
			local is_enum = ctype == "enum"
			local is_flags = ctype == "flags"
			local is_v3f = ctype == "v3f"
			local is_field = ctype == "string" or ctype == "int" or
				ctype == "float" or ctype == "path" or ctype == "filepath"
			local is_fallback = not (is_bool or is_enum or is_flags or is_v3f or is_field)

			if is_fallback then
				-- Key bindings, noise parameters: original component, bigger text.
				local avail_w = card_w - cpad - reset_sz - 0.28 - cpad
				local cfs, used_h = comp:get_formspec(avail_w)
				local card_h = math.max(used_h or 0.8, 0.8) + 0.70
				add(lp.bg(0, cy, card_w, card_h, "dark"))
				add("container[" .. lp.n(cpad) .. "," .. lp.n(cy + 0.28) .. "]")
				add("style_type[label;font_size=*1.15]")
				add("style_type[button_key;font_size=*1.25]")
				add(cfs)
				add("container_end[]")
				if core.settings:has(sname) then
					add(lp_reset_button(lp, i, comp, reset_x, cy + 0.26, reset_sz))
				end
				cy = cy + card_h + 0.16
			else
				local label_lines = lp_wrap(label, text_w, 1.22)
				local desc = lp_desc_lines(setting, text_w)
				local ctrl_h = 1.50
				if is_flags then
					local rows = math.ceil(#(setting.possible or {}) / 2)
					ctrl_h = math.max(1.50, rows * 1.54 - 0.04)
				end
				local text_h = 0.26 + #label_lines * 0.98 + 0.04 + #desc * 0.80 + 0.24
				local card_h = math.max(ctrl_h + 0.56, text_h)
				add(lp.bg(0, cy, card_w, card_h, "dark"))
				local lly = cy + 0.26
				for _, line in ipairs(label_lines) do
					add(lp.label(cpad, lly, line,
						{ size = "*1.22", bold = true, color = C.title }))
					lly = lly + 0.98
				end
				local dly = lly + 0.04
				for _, line in ipairs(desc) do
					add(lp.label(cpad, dly, line,
						{ size = "*1.00", color = C.muted }))
					dly = dly + 0.80
				end

				local ctrl_y = cy + (card_h - ctrl_h) / 2
				local reset_y = cy + (card_h - reset_sz) / 2
				if core.settings:has(sname) then
					add(lp_reset_button(lp, i, comp, reset_x, reset_y, reset_sz))
				end

				if is_bool then
					local bv = core.settings:get_bool(sname, core.is_yes(setting.default))
					local bname = "lp_bool_" .. sname
					add(lp.btn_style(bname, bv and "primary" or "ghost", ";font_size=*1.15"))
					add("button[" .. lp.rect(ctrl_x, ctrl_y, ctrl_w, 1.50) .. ";" .. bname .. ";" ..
						lp_esc(bv and fgettext("Enabled") or fgettext("Disabled")) .. "]")
				elseif is_enum then
					local sel = value or setting.default
					local labels_e = setting.option_labels or {}
					local items = {}
					for idx, opt in ipairs(setting.values) do
						items[idx] = lp_esc(labels_e[opt] or opt)
					end
					local sel_idx = table.indexof(setting.values, sel)
					if sel_idx < 1 then
						sel_idx = 1
					end
					add(lp_field_style(lp, sname, 1.22))
					add(lp_field_bg(lp, ctrl_x, ctrl_y, ctrl_w, 1.50))
					add("dropdown[" .. lp.n(ctrl_x + 0.16) .. "," .. lp.n(ctrl_y + 0.32) .. ";" ..
						lp.n(ctrl_w - 0.32) .. ";" .. sname .. ";" .. table.concat(items, ",") ..
						";" .. sel_idx .. ";true]")
				elseif is_field then
					local fval = value or setting.default or ""
					local btn_w = math.min(2.30, ctrl_w * 0.34)
					local fw = ctrl_w - btn_w - 0.16
					add(lp_field_style(lp, sname, 1.15))
					add(lp_field_bg(lp, ctrl_x, ctrl_y, fw, 1.50))
					add("field[" .. lp.rect(ctrl_x + 0.20, ctrl_y + 0.14, fw - 0.40, 1.22) ..
						";" .. sname .. ";;" .. lp_esc(fval) .. "]")
					add("field_enter_after_edit[" .. sname .. ";true]")
					add("field_close_on_enter[" .. sname .. ";false]")
					add(lp.btn_style("set_" .. sname, "ghost", ";font_size=*1.12"))
					add("button[" .. lp.rect(ctrl_x + ctrl_w - btn_w, ctrl_y, btn_w, 1.50) ..
						";set_" .. sname .. ";" .. lp_esc(fgettext("Set")) .. "]")
				elseif is_v3f then
					local vec = vector.from_string(value or setting.default or "0,0,0")
					local btn_w = math.min(2.10, ctrl_w * 0.30)
					local gapf = 0.10
					local fw = (ctrl_w - btn_w - 0.16 - 2 * gapf) / 3
					for k, axis in ipairs({"x", "y", "z"}) do
						local fx = ctrl_x + (k - 1) * (fw + gapf)
						add(lp_field_style(lp, sname .. "_" .. axis, 1.15))
						add(lp_field_bg(lp, fx, ctrl_y, fw, 1.50))
						add("field[" .. lp.rect(fx + 0.16, ctrl_y + 0.14, fw - 0.32, 1.22) ..
							";" .. sname .. "_" .. axis .. ";;" ..
							lp_esc(string.format("%g", vec[axis] or 0)) .. "]")
						add("field_enter_after_edit[" .. sname .. "_" .. axis .. ";true]")
						add("field_close_on_enter[" .. sname .. "_" .. axis .. ";false]")
					end
					add(lp.btn_style("set_" .. sname, "ghost", ";font_size=*1.12"))
					add("button[" .. lp.rect(ctrl_x + ctrl_w - btn_w, ctrl_y, btn_w, 1.50) ..
						";set_" .. sname .. ";" .. lp_esc(fgettext("Set")) .. "]")
				elseif is_flags then
					local possible = setting.possible or {}
					local state = {}
					for _, p in ipairs(possible) do
						state[p] = false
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
					if value then
						apply_flags(value)
					end
					local col_w = (ctrl_w - 0.16) / 2
					local bh = 1.42
					for k, p in ipairs(possible) do
						local col = (k - 1) % 2
						local row = math.floor((k - 1) / 2)
						local bx = ctrl_x + col * (col_w + 0.16)
						local by = cy + (card_h - ctrl_h) / 2 + row * (bh + 0.12)
						local fname = "lp_flag_" .. sname .. "_" .. p
						add(lp.btn_style(fname, state[p] and "primary" or "ghost",
							";font_size=*1.05"))
						add("button[" .. lp.rect(bx, by, col_w, bh) .. ";" .. fname .. ";" ..
							lp_esc(fgettext(p)) .. "]")
					end
				end
				cy = cy + card_h + 0.16
			end
		end
	end

	add("scroll_container_end[]")
	if cy > content_h then
		add("scrollbar[" .. lp.rect(cx + cw - 0.38 - bar_w, content_y, bar_w, content_h) ..
			";vertical;rightscroll;" .. lp.n(dialogdata.rightscroll or 0) .. "]")
	end

	-- Footer: back and toggles.
	local foot_mult = 1.05
	local back_txt = fgettext("Back")
	local adv_txt = fgettext("Advanced settings")
	local tech_txt = fgettext("Technical names")
	local back_w = lp_btn_width(back_txt, 2.60, foot_mult)
	local adv_w = lp_btn_width(adv_txt, 4.40, foot_mult)
	local tech_w = lp_btn_width(tech_txt, 4.00, foot_mult)
	local max_w = W - 2 * m
	if back_w + adv_w + tech_w + 0.48 > max_w then
		foot_mult = 0.95
		back_w = lp_btn_width(back_txt, 2.30, foot_mult)
		adv_w = lp_btn_width(adv_txt, 3.80, foot_mult)
		tech_w = lp_btn_width(tech_txt, 3.40, foot_mult)
	end
	local fmult = string.format("%.2f", foot_mult)
	local fx = m
	add(lp.btn_style("back", "ghost", ";font_size=*" .. fmult))
	add("button[" .. lp.rect(fx, foot_y, back_w, BTN_H) .. ";back;" .. lp_esc(back_txt) .. "]")
	fx = fx + back_w + 0.24
	add(lp.btn_style("lp_toggle_advanced", show_advanced and "primary" or "ghost",
		";font_size=*" .. fmult))
	add("button[" .. lp.rect(fx, foot_y, adv_w, BTN_H) .. ";lp_toggle_advanced;" ..
		lp_esc(adv_txt) .. "]")
	fx = fx + adv_w + 0.24
	add(lp.btn_style("lp_toggle_technical", show_technical and "primary" or "ghost",
		";font_size=*" .. fmult))
	add("button[" .. lp.rect(fx, foot_y, tech_w, BTN_H) .. ";lp_toggle_technical;" ..
		lp_esc(tech_txt) .. "]")
	fx = fx + tech_w + 0.30
	if fx + 4.8 < W - m then
		add(lp.label(W - m - 4.8, foot_y + 0.40, "LuaCraft  -  Luanti 5.18.1",
			{ size = "*0.90", color = C.faint, align = "right", w = 4.8, h = 0.7 }))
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
