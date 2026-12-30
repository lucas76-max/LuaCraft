-- LuaCraft
-- Shared look and feel for the LuaCraft main menu.
-- Monochrome theme: black, white and greys only.
-- SPDX-License-Identifier: LGPL-2.1-or-later

lp_theme = {}

-- Overall formspec geometry. The menu fits a 16:9 landscape screen.
lp_theme.W = 18.4
lp_theme.H = 10.3
lp_theme.SIDEBAR_W = 4.3
lp_theme.CONTENT_X = 4.72
lp_theme.CONTENT_Y = 0.42
lp_theme.CONTENT_W = 13.2
lp_theme.CONTENT_H = 8.4

-- Independent section titles on the left, over the background picture.
lp_theme.TITLE_X = 0.34
lp_theme.TITLE_Y = 2.34
lp_theme.TITLE_STEP = 1.08
lp_theme.TITLE_FS = 1.28

-- Background screenshots in colour (resized to 1600 px wide), taken from
-- Wikimedia Commons; see README.md and the About tab for credits.
lp_theme.backgrounds = {
	{
		file = "lp_shot_1.jpg",
		title = "Minetest Game 5.1.0",
		author = "Perttu Ahola; Minetest developers",
		license = "CC BY-SA 3.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_Game_Version_5.1.0.jpg",
	},
	{
		file = "lp_shot_2.jpg",
		title = "Minetest 5.3.0 with default textures",
		author = "SoylentCow",
		license = "CC BY-SA 4.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest-5.3.0-texture-default.jpg",
	},
	{
		file = "lp_shot_3.jpg",
		title = "Minetest 5.2.0, screenshot 1",
		author = "AirSThib",
		license = "CC BY-SA 4.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot1.png",
	},
	{
		file = "lp_shot_4.jpg",
		title = "Minetest 5.2.0, screenshot 4",
		author = "AirSThib",
		license = "CC BY-SA 4.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot4.png",
	},
	{
		file = "lp_shot_5.jpg",
		title = "Minetest 0.5.5, Exile game",
		author = "Dokimi, Mantar et al.",
		license = "CC BY-SA 3.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest0.5.5%E2%80%93Game-Exile,A_shelter.jpeg",
	},
	{
		file = "lp_shot_6.jpg",
		title = "Minetest 5.2.0, screenshot 2",
		author = "AirSThib",
		license = "CC BY-SA 4.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot2.png",
	},
	{
		file = "lp_shot_7.jpg",
		title = "Minetest 5.2.0, screenshot 3",
		author = "AirSThib",
		license = "CC BY-SA 4.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot3.png",
	},
	{
		file = "lp_shot_8.jpg",
		title = "Minetest screenshot",
		author = "Perttu Ahola, Vanessa Ezekowitz, et al.",
		license = "CC BY-SA 3.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_screenshot.png",
	},
	{
		file = "lp_shot_9.jpg",
		title = "Minetest screenshot 2",
		author = "Kotolegokot",
		license = "CC BY-SA 3.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_screenshot_2.png",
	},
	{
		file = "lp_shot_10.jpg",
		title = "Minetest screenshot Sans titre2",
		author = "cisoun",
		license = "CC BY-SA 4.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Minetest_screenshot_Sans_titre2.jpg",
	},
	{
		file = "lp_shot_11.jpg",
		title = "Nodecore (Minetest), screenshot",
		author = "Aaron Suen; screenshot PantheraLeo1359531",
		license = "CC BY-SA 3.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Nodecore_(Minetest)_Screenshot_20230121_125928.png",
	},
	{
		file = "lp_shot_12.jpg",
		title = "Development test Minetest 5.6.1",
		author = "Minetest Team; screenshot PantheraLeo1359531",
		license = "CC BY-SA 3.0",
		source = "Wikimedia Commons",
		url = "https://commons.wikimedia.org/wiki/File:Development_test_Minetest_5.6.1_Screenshot_20230103_181657.png",
	},
}

--- Index (0-based) of the background used by the menu and the loading screen.
function lp_theme.bg_index()
	local n = #lp_theme.backgrounds
	local idx = tonumber(core.settings:get("lp_bg_index"))
	if not idx or idx < 0 or idx >= n then
		idx = math.random(0, n - 1)
		core.settings:set("lp_bg_index", tostring(idx))
	end
	return idx
end

--- Pick a new random background for this session (also read by the loading screen).
function lp_theme.pick_background()
	local idx = math.random(0, #lp_theme.backgrounds - 1)
	core.settings:set("lp_bg_index", tostring(idx))
	return idx
end

function lp_theme.bg_entry()
	return lp_theme.backgrounds[lp_theme.bg_index() + 1]
end

--- Fade overlay on menu changes. lp_theme.fade goes from 1 (black) to 0.
lp_theme.fade = 0
local fade_token = 0
function lp_theme.trigger_fade()
	-- The main menu has no core.after() timer (it only exists in game/client).
	-- Without a timer, skip the fade instead of raising a Lua error.
	if type(core.after) ~= "function" then
		lp_theme.fade = 0
		return
	end
	fade_token = fade_token + 1
	local token = fade_token
	lp_theme.fade = 1
	local steps = 8
	local i = 0
	local function tick()
		if token ~= fade_token then
			return
		end
		i = i + 1
		lp_theme.fade = math.max(0, 1 - i / steps)
		if ui and ui.update then
			ui.update()
		end
		if i < steps then
			core.after(0.03, tick)
		end
	end
	core.after(0.03, tick)
end

function lp_theme.fade_overlay()
	if lp_theme.fade <= 0 then
		return ""
	end
	local a = math.floor(lp_theme.fade * 255 + 0.5)
	return "box[0,0;" .. lp_theme.n(lp_theme.W) .. "," .. lp_theme.n(lp_theme.H) ..
		";#050505" .. string.format("%02X", a) .. "]"
end
lp_theme.CARD_Y = 1.54
lp_theme.CARD_H = 6.48
lp_theme.GAMEBAR_Y = 8.95
lp_theme.GAMEBAR_H = 0.95

lp_theme.C = {
	title = "#FFFFFF",
	text = "#EDEDED",
	muted = "#9A9A9A",
	faint = "#666666",
	accent = "#FFFFFF",
	accent_strong = "#FFFFFF",
	accent_dark = "#050505",
	primary = "#F2F2F2",
	primary_text = "#050505",
	danger = "#E6E6E6",
	success = "#D0D0D0",
	warning = "#BDBDBD",
	bg = "#050505",
	sidebar = "#080808",
	line = "#1E1E1E",
	line_soft = "#161616",
	card = "#0D0D0D",
	card_dark = "#090909",
	field = "#0A0A0A",
}

function lp_theme.tex(name)
	return core.formspec_escape(defaulttexturedir .. name)
end

function lp_theme.esc(value)
	return core.formspec_escape(tostring(value or ""))
end

function lp_theme.n(value)
	return string.format("%.2f", value)
end

function lp_theme.rect(x, y, w, h)
	return lp_theme.n(x) .. "," .. lp_theme.n(y) .. ";" .. lp_theme.n(w) .. "," .. lp_theme.n(h)
end

--- 9-sliced rounded background. Variant is "panel", "card" or "dark".
function lp_theme.bg(x, y, w, h, variant)
	local files = {
		panel = { file = "lp_panel.png", middle = 20 },
		card = { file = "lp_card.png", middle = 16 },
		dark = { file = "lp_card_dark.png", middle = 12 },
	}
	local v = files[variant or "card"]
	return "background9[" .. lp_theme.rect(x, y, w, h) .. ";" ..
		lp_theme.tex(v.file) .. ";false;" .. v.middle .. "]"
end

--- Thin horizontal rule.
function lp_theme.line(x, y, w, color)
	return "box[" .. lp_theme.rect(x, y, w, 0.014) .. ";" .. (color or lp_theme.C.line) .. "]"
end

--- Style a named button. Kinds: default, primary, danger, ghost, nav, nav_active.
function lp_theme.btn_style(name, kind, extra)
	local presets = {
		default = { "lp_btn.png", "lp_btn_hover.png", "lp_btn_pressed.png",
			lp_theme.C.text, "" },
		primary = { "lp_btn_primary.png", "lp_btn_primary_hover.png",
			"lp_btn_primary_pressed.png", lp_theme.C.primary_text, ";font=bold" },
		danger = { "lp_btn_danger.png", "lp_btn_danger_hover.png",
			"lp_btn_danger_pressed.png", lp_theme.C.danger, "" },
		ghost = { "lp_btn_ghost.png", "lp_btn_ghost_hover.png",
			"lp_btn_ghost_pressed.png", "#D6D6D6", "" },
		nav = { "lp_nav.png", "lp_nav_hover.png", "lp_nav_pressed.png",
			"#A6A6A6", "" },
		nav_active = { "lp_nav_active.png", "lp_nav_active_hover.png",
			"lp_nav_active_pressed.png", lp_theme.C.primary_text, ";font=bold" },
		title = { "lp_title.png", "lp_title_hover.png", "lp_title_pressed.png",
			"#A0A0A0", ";font=bold" },
		title_active = { "lp_title_active.png", "lp_title_active_hover.png",
			"lp_title_active_pressed.png", lp_theme.C.title, ";font=bold" },
	}
	local p = presets[kind or "default"] or presets.default
	return "style[" .. name .. ";bgimg=" .. lp_theme.tex(p[1]) ..
		";bgimg_hovered=" .. lp_theme.tex(p[2]) ..
		";bgimg_pressed=" .. lp_theme.tex(p[3]) ..
		";bgimg_middle=10;textcolor=" .. p[4] .. p[5] .. (extra or "") .. "]"
end

--- Remove the default chrome from an image_button used as an icon button.
function lp_theme.icon_button_style(names, padding)
	return "style[" .. names .. ";border=false;" ..
		"bgimg=" .. lp_theme.tex("lp_iconbtn.png") .. ";" ..
		"bgimg_hovered=" .. lp_theme.tex("lp_iconbtn_hover.png") .. ";" ..
		"bgimg_pressed=" .. lp_theme.tex("lp_iconbtn_pressed.png") .. ";" ..
		"bgimg_middle=10;padding=" .. (padding or 2) .. "]"
end

--- Inline styled label. Labels have no name, so the type style is emitted
--- directly before the element. opts: size, bold, color, align, w, h.
function lp_theme.label(x, y, text, opts)
	opts = opts or {}
	local style = "style_type[label;font=" .. (opts.bold and "bold" or "normal") ..
		";font_size=" .. (opts.size or "*1.0") ..
		";textcolor=" .. (opts.color or lp_theme.C.text) ..
		";halign=" .. (opts.align or "left") .. ";valign=top]"
	if opts.w then
		return style .. "label[" .. lp_theme.rect(x, y, opts.w, opts.h or 0.5) .. ";" ..
			lp_theme.esc(text) .. "]"
	end
	return style .. "label[" .. lp_theme.n(x) .. "," .. lp_theme.n(y) .. ";" ..
		lp_theme.esc(text) .. "]"
end

--- Small uppercase section label.
function lp_theme.micro(x, y, text, opts)
	opts = opts or {}
	opts.size = opts.size or "*0.78"
	opts.bold = true
	opts.color = opts.color or lp_theme.C.muted
	return lp_theme.label(x, y, string.upper(text), opts)
end

--- Page heading inside the content area.
function lp_theme.heading(title, subtitle)
	local out = lp_theme.label(0.0, 0.12, title,
		{ size = "*2.0", bold = true, color = lp_theme.C.title })
	if subtitle and subtitle ~= "" then
		out = out .. lp_theme.label(0.02, 0.82, subtitle,
			{ size = "*0.94", color = lp_theme.C.muted })
	end
	out = out .. lp_theme.line(0, 1.32, lp_theme.CONTENT_W)
	return out
end

--- Rounded text input with an optional label above it.
--- y is the top of the input box itself.
function lp_theme.field(x, y, w, name, label, default, is_pwd)
	local out = ""
	if label and label ~= "" then
		out = out .. lp_theme.label(x + 0.02, y - 0.27, label,
			{ size = "*0.78", bold = true, color = lp_theme.C.muted })
	end
	out = out .. "background9[" .. lp_theme.rect(x, y, w, 0.6) .. ";" ..
		lp_theme.tex("lp_field.png") .. ";false;12]"
	if is_pwd then
		out = out .. "pwdfield[" .. lp_theme.rect(x + 0.16, y + 0.08, w - 0.32, 0.44) ..
			";" .. name .. ";]"
	else
		out = out .. "field[" .. lp_theme.rect(x + 0.16, y + 0.08, w - 0.32, 0.44) ..
			";" .. name .. ";;" .. lp_theme.esc(default or "") .. "]"
	end
	return out
end

--- Icon button helper (image_button + tooltip).
function lp_theme.icon_button(name, x, y, size, texture, tooltip)
	local out = lp_theme.icon_button_style(name, 2) ..
		"image_button[" .. lp_theme.rect(x, y, size, size) .. ";" ..
		lp_theme.tex(texture) .. ";" .. name .. ";]"
	if tooltip and tooltip ~= "" then
		out = out .. "tooltip[" .. name .. ";" .. lp_theme.esc(tooltip) .. "]"
	end
	return out
end

--- Search/text field with a rounded monochrome background.
function lp_theme.search_field(x, y, w, h, name, value)
	local out = "style[" .. name .. ";border=false;bgcolor=#00000000;textcolor=" ..
		lp_theme.C.title .. ";font_size=*1.08]" ..
		"background9[" .. lp_theme.rect(x, y, w, h) .. ";" ..
		lp_theme.tex("lp_field.png") .. ";false;12]" ..
		"field[" .. lp_theme.rect(x + 0.16, y + 0.08, w - 0.32, h - 0.16) ..
		";" .. name .. ";;" .. lp_theme.esc(value or "") .. "]"
	return out
end

--- Type style for all buttons, matching lp_theme.btn_style presets.
function lp_theme.button_type_style(kind)
	local presets = {
		default = { "lp_btn.png", "lp_btn_hover.png", "lp_btn_pressed.png",
			lp_theme.C.text, "" },
		ghost = { "lp_btn_ghost.png", "lp_btn_ghost_hover.png",
			"lp_btn_ghost_pressed.png", "#D6D6D6", "" },
		primary = { "lp_btn_primary.png", "lp_btn_primary_hover.png",
			"lp_btn_primary_pressed.png", lp_theme.C.primary_text, ";font=bold" },
	}
	local p = presets[kind or "default"] or presets.default
	return "style_type[button;bgimg=" .. lp_theme.tex(p[1]) ..
		";bgimg_hovered=" .. lp_theme.tex(p[2]) ..
		";bgimg_pressed=" .. lp_theme.tex(p[3]) ..
				";bgimg_middle=10;textcolor=" .. p[4] .. p[5] ..
			";border=false;font_size=*1.04]"
end

--- New-style full-screen dialog body: colour screenshot, dark veil and
--- monochrome widget styles. Same look as the native menu and the Lua tabs.
function lp_theme.dialog_body(w, h)
	local C = lp_theme.C
	local bg = lp_theme.bg_entry()
	return table.concat({
		"bgcolor[" .. C.bg .. ";true]",
		lp_theme.global_styles(),
		"image[0,0;" .. lp_theme.n(w) .. "," .. lp_theme.n(h) .. ";" ..
			lp_theme.esc(defaulttexturedir .. bg.file) .. "]",
		"box[0,0;" .. lp_theme.n(w) .. "," .. lp_theme.n(h) .. ";#050505C4]",
		"style_type[label;textcolor=" .. C.text .. ";font_size=*1.15]",
		"style_type[field;border=false;bgcolor=" .. C.field ..
			";textcolor=" .. C.title .. ";font_size=*1.08]",
		"style_type[pwdfield;border=false;bgcolor=" .. C.field ..
			";textcolor=" .. C.title .. ";font_size=*1.08]",
		"style_type[textarea;border=false;bgcolor=" .. C.field ..
			";textcolor=" .. C.title .. ";font_size=*1.08]",
		"style_type[checkbox;textcolor=" .. C.text .. ";font_size=*1.08]",
		"style_type[hypertext;textcolor=" .. C.text .. ";font_size=*1.05]",
		"style_type[table;font_size=*1.02]",
		lp_theme.button_type_style("ghost"),
		"style_type[image_button;border=false]",
	})
end

--- Wrap a classic Lua dialog with the LuaCraft monochrome look: background
--- screenshot, dark veil and monochrome widget styles. Used for every dialog
--- that does not already use lp_theme.dialog_body (ContentDB, package page).
function lp_theme.style_formspec(fs)
	if type(fs) ~= "string" or fs == "" then
		return fs
	end
	-- Already themed (dialog_body draws one of the lp_shot_* pictures).
	if fs:find("lp_shot_", 1, true) then
		return fs
	end
	local w, h = fs:match("size%[([%d%.%-]+),([%d%.%-]+)")
	w = tonumber(w)
	h = tonumber(h)
	if not w or not h or w <= 0 or h <= 0 then
		return fs
	end
	if not fs:find("size%[[^%]]*%]") then
		return fs
	end
	-- Drop the opaque default background so the screenshot shows.
	fs = fs:gsub("bgcolor%[[^%]]*%]", "")
	local _, e = fs:find("size%[[^%]]*%]")
	if not e then
		return fs
	end
	local theme = table.concat({
		lp_theme.dialog_body(w, h),
		"style_type[table;font_size=*1.0]",
		"style_type[dropdown;textcolor=" .. lp_theme.C.title .. ";bgcolor=" ..
			lp_theme.C.field .. ";border=false]",
	}, "")
	return fs:sub(1, e) .. theme .. fs:sub(e + 1)
end

--- Global style rules for the main menu formspec.
function lp_theme.global_styles()
	local t = lp_theme.tex
	return table.concat({
		"style_type[button;border=false;bgimg=", t("lp_btn.png"),
			";bgimg_middle=10;font=bold;textcolor=", lp_theme.C.text, "]",
		"style_type[button:hovered;bgimg=", t("lp_btn_hover.png"), "]",
		"style_type[button:pressed;bgimg=", t("lp_btn_pressed.png"), "]",
		"style_type[field,pwdfield,textarea;border=false;textcolor=",
			lp_theme.C.text, ";font_size=*1.05]",
		"style_type[label;textcolor=", lp_theme.C.text, "]",
	})
end

return lp_theme
