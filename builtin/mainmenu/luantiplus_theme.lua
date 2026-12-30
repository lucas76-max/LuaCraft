-- LuaCraft
-- Minimal black and white theme for the LuaCraft formspecs.
-- Only basic formspec elements are used so that Minetest/Luanti 5.5 and
-- older clients can display the menus.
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

-- Independent section titles on the left.
lp_theme.TITLE_X = 0.34
lp_theme.TITLE_Y = 2.34
lp_theme.TITLE_STEP = 1.08
lp_theme.TITLE_FS = 1.28

lp_theme.CARD_Y = 1.54
lp_theme.CARD_H = 6.48
lp_theme.GAMEBAR_Y = 8.95
lp_theme.GAMEBAR_H = 0.95

-- Background screenshots in colour, taken from Wikimedia Commons;
-- see README.md and the About tab for credits.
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

-- The menu no longer animates a fade overlay.
lp_theme.fade = 0
function lp_theme.trigger_fade()
	lp_theme.fade = 0
end

function lp_theme.fade_overlay()
	return ""
end

-- Plain black and white palette: no accent colours.
lp_theme.C = {
	title = "#FFFFFF",
	text = "#FFFFFF",
	muted = "#FFFFFF",
	faint = "#FFFFFF",
	accent = "#FFFFFF",
	accent_strong = "#FFFFFF",
	accent_dark = "#000000",
	primary = "#FFFFFF",
	primary_text = "#FFFFFF",
	danger = "#FFFFFF",
	success = "#FFFFFF",
	warning = "#FFFFFF",
	bg = "#000000",
	sidebar = "#000000",
	line = "#000000",
	line_soft = "#000000",
	card = "#000000",
	card_dark = "#000000",
	field = "#000000",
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

-- No decorative backgrounds, lines or styles.
function lp_theme.bg(_x, _y, _w, _h, _variant)
	return ""
end

function lp_theme.line(_x, _y, _w, _color)
	return ""
end

function lp_theme.btn_style(_name, _kind, _extra)
	return ""
end

function lp_theme.icon_button_style(_names, _padding)
	return ""
end

function lp_theme.button_type_style(_kind)
	return ""
end

function lp_theme.global_styles()
	return ""
end

--- Plain white label. opts is accepted for compatibility but ignored.
function lp_theme.label(x, y, text, _opts)
	return "label[" .. lp_theme.n(x) .. "," .. lp_theme.n(y) .. ";" ..
		lp_theme.esc(text) .. "]"
end

--- Small uppercase section label.
function lp_theme.micro(x, y, text, _opts)
	return lp_theme.label(x, y, string.upper(text or ""))
end

--- Page heading inside the content area.
function lp_theme.heading(title, subtitle)
	local out = lp_theme.label(0.0, 0.12, title)
	if subtitle and subtitle ~= "" then
		out = out .. lp_theme.label(0.02, 0.82, subtitle)
	end
	return out
end

--- Simple text input with a label.
function lp_theme.field(x, y, w, name, label, default, is_pwd)
	if is_pwd then
		return "pwdfield[" .. lp_theme.rect(x, y, w, 0.6) .. ";" .. name .. ";" ..
			lp_theme.esc(label or "") .. "]"
	end
	return "field[" .. lp_theme.rect(x, y, w, 0.6) .. ";" .. name .. ";" ..
		lp_theme.esc(label or "") .. ";" .. lp_theme.esc(default or "") .. "]"
end

--- Plain text button used where an icon button was used before.
function lp_theme.icon_button(name, x, y, size, _texture, tooltip)
	local label = tooltip or name
	local w = math.max(size or 0.6, #label * 0.22 + 0.35)
	return "button[" .. lp_theme.rect(x, y, w, size or 0.6) .. ";" .. name .. ";" ..
		lp_theme.esc(label) .. "]"
end

--- Plain search field.
function lp_theme.search_field(x, y, w, h, name, value)
	return "field[" .. lp_theme.rect(x, y, w, h) .. ";" .. name .. ";;" ..
		lp_theme.esc(value or "") .. "]"
end

--- Solid black background, no image and no styles.
function lp_theme.dialog_body(_w, _h)
	return "bgcolor[#000000;true]"
end

--- Give a classic dialog a solid black background.
function lp_theme.style_formspec(fs)
	if type(fs) ~= "string" or fs == "" then
		return fs
	end
	if not fs:find("size%[[^%]]*%]") then
		return fs
	end
	fs = fs:gsub("bgcolor%[[^%]]*%]", "")
	local _, e = fs:find("size%[[^%]]*%]")
	if not e then
		return fs
	end
	return fs:sub(1, e) .. "bgcolor[#000000;true]" .. fs:sub(e + 1)
end

return lp_theme
