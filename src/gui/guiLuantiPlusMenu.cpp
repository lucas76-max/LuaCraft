// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Native monochrome main menu prototype (C++ / Irrlicht 2D).
// Background screenshots: Wikimedia Commons, CC BY-SA 3.0 / 4.0 (see README).

#include "guiLuantiPlusMenu.h"
#include "client/fontengine.h"
#include "client/guiscalingfilter.h"
#include "client/renderingengine.h"
#include "config.h"
#include "filesys.h"
#include "gettext.h"
#include "irrString.h"
#include "porting.h"
#include "settings.h"
#include "util/numeric.h"

#include <IGUIEnvironment.h>
#include <IGUIFont.h>
#include <IVideoDriver.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>
#include <vector>

namespace {

const char *const BG_FILES[] = {
	"lp_shot_1.jpg", "lp_shot_2.jpg", "lp_shot_3.jpg",
	"lp_shot_4.jpg", "lp_shot_5.jpg", "lp_shot_6.jpg",
};

const char *const BG_TITLES[] = {
	"Minetest Game 5.1.0",
	"Minetest 5.3.0 with default textures",
	"Minetest 5.2.0, screenshot 1",
	"Minetest 5.2.0, screenshot 4",
	"Minetest 0.5.5, Exile game",
	"Minetest 5.2.0, screenshot 2",
};

// One line per background image: title, author, license, source.
const char *const BG_CREDIT_LINES[] = {
	"Minetest Game 5.1.0 - Perttu Ahola; Minetest developers - CC BY-SA 3.0 - Wikimedia Commons",
	"Minetest 5.3.0 with default textures - SoylentCow - CC BY-SA 4.0 - Wikimedia Commons",
	"Minetest 5.2.0, screenshot 1 - AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
	"Minetest 5.2.0, screenshot 4 - AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
	"Minetest 0.5.5, Exile game - Dokimi, Mantar et al. - CC BY-SA 3.0 - Wikimedia Commons",
	"Minetest 5.2.0, screenshot 2 - AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
};

const video::SColor COL_TITLE(255, 255, 255, 255);
const video::SColor COL_MUTED(255, 154, 154, 154);
const video::SColor COL_FAINT(255, 122, 122, 122);
const video::SColor COL_BODY(255, 184, 184, 184);
const video::SColor COL_LINE(255, 30, 30, 30);
const video::SColor COL_INACTIVE(255, 160, 160, 160);
const video::SColor COL_BTN_TEXT(255, 214, 214, 214);

unsigned int fontPx(f32 u, f32 mult)
{
	return (unsigned int)std::max(9.0f, u * 0.30f * mult);
}

// The font engine multiplies the requested size by the display density and
// gui_scaling. Divide by that factor so a size in pixels gives text of that
// pixel height on screen (phones have a density of 2 to 4).
f32 textScale()
{
	return std::max(0.25f, RenderingEngine::getDisplayDensity() *
			g_settings->getFloat("gui_scaling"));
}

gui::IGUIFont *getFontPx(unsigned int px, bool bold)
{
	const unsigned int size = (unsigned int)std::max(1.0f,
			std::round((f32)px / textScale()));
	FontSpec spec(size, FM_Standard, bold, false);
	return g_fontengine->getFont(spec);
}

unsigned int textWidth(const std::string &text, unsigned int px, bool bold)
{
	gui::IGUIFont *font = getFontPx(px, bold);
	if (!font)
		return 0;
	return font->getDimension(utf8_to_wide(text).c_str()).Width;
}

void drawString(video::IVideoDriver *driver, const core::rect<s32> *clip,
		const std::string &text, s32 x, s32 y, unsigned int px, bool bold,
		video::SColor color, bool shadow = true)
{
	(void)driver;
	if (text.empty())
		return;
	gui::IGUIFont *font = getFontPx(px, bold);
	if (!font)
		return;
	core::stringw wtext(utf8_to_wide(text).c_str());
	const core::dimension2d<u32> dim = font->getDimension(wtext.c_str());
	const s32 w = (s32)dim.Width + 6;
	const s32 h = (s32)dim.Height + 6;
	if (shadow) {
		const s32 off = std::max<s32>(1, (s32)px / 18);
		core::rect<s32> sr(x + off, y + off, x + off + w, y + off + h);
		font->draw(wtext, sr, video::SColor(190, 0, 0, 0), false, false, clip);
	}
	core::rect<s32> r(x, y, x + w, y + h);
	font->draw(wtext, r, color, false, false, clip);
}

void drawStringCentered(video::IVideoDriver *driver, const core::rect<s32> *clip,
		const std::string &text, const core::rect<s32> &box, unsigned int px,
		bool bold, video::SColor color, bool shadow = false)
{
	gui::IGUIFont *font = getFontPx(px, bold);
	if (!font)
		return;
	const core::dimension2d<u32> dim = font->getDimension(utf8_to_wide(text).c_str());
	const s32 x = box.UpperLeftCorner.X + (box.getWidth() - (s32)dim.Width) / 2;
	const s32 y = box.UpperLeftCorner.Y + (box.getHeight() - (s32)dim.Height) / 2;
	drawString(driver, clip, text, x, y, px, bold, color, shadow);
}

std::vector<std::string> wrapText(const std::string &text, unsigned int px,
		bool bold, s32 maxw)
{
	std::vector<std::string> out;
	gui::IGUIFont *font = getFontPx(px, bold);
	size_t pos = 0;
	while (pos <= text.size()) {
		const size_t nl = text.find('\n', pos);
		const std::string para = text.substr(pos,
				nl == std::string::npos ? std::string::npos : nl - pos);
		std::string line;
		size_t i = 0;
		while (i < para.size()) {
			while (i < para.size() && para[i] == ' ')
				i++;
			size_t j = i;
			while (j < para.size() && para[j] != ' ')
				j++;
			if (j == i)
				break;
			const std::string word = para.substr(i, j - i);
			const std::string cand = line.empty() ? word : line + " " + word;
			if (!line.empty() && font &&
					(s32)font->getDimension(utf8_to_wide(cand).c_str()).Width > maxw) {
				out.push_back(line);
				line = word;
			} else {
				line = cand;
			}
			i = j;
		}
		out.push_back(line);
		if (nl == std::string::npos)
			break;
		pos = nl + 1;
	}
	return out;
}

// 9-slice drawing with scalable corners (middle is a source-texture size).
void drawNine(video::IVideoDriver *driver, video::ITexture *tex,
		const core::rect<s32> &dst, s32 middle, const core::rect<s32> *clip, f32 u)
{
	if (!tex)
		return;
	const core::dimension2d<u32> ts = tex->getOriginalSize();
	const s32 tw = (s32)ts.Width, th = (s32)ts.Height;
	s32 m = std::min(middle, std::min(tw / 2 - 1, th / 2 - 1));
	if (m < 1 || dst.getWidth() < 2 || dst.getHeight() < 2) {
		driver->draw2DImage(tex, dst, core::rect<s32>(0, 0, tw, th), clip,
				nullptr, true);
		return;
	}
	const s32 b = std::max<s32>(2, (s32)(m * u / 70.0f));
	const s32 bx = std::min(b, dst.getWidth() / 2);
	const s32 by = std::min(b, dst.getHeight() / 2);
	const s32 sx[4] = {0, m, tw - m, tw};
	const s32 sy[4] = {0, m, th - m, th};
	const s32 dx[4] = {dst.UpperLeftCorner.X, dst.UpperLeftCorner.X + bx,
			dst.LowerRightCorner.X - bx, dst.LowerRightCorner.X};
	const s32 dy[4] = {dst.UpperLeftCorner.Y, dst.UpperLeftCorner.Y + by,
			dst.LowerRightCorner.Y - by, dst.LowerRightCorner.Y};
	for (int y = 0; y < 3; y++) {
		for (int x = 0; x < 3; x++) {
			if (dx[x + 1] <= dx[x] || dy[y + 1] <= dy[y])
				continue;
			core::rect<s32> d(dx[x], dy[y], dx[x + 1], dy[y + 1]);
			core::rect<s32> s(sx[x], sy[y], sx[x + 1], sy[y + 1]);
			draw2DImageFilterScaled(driver, tex, d, s, clip, nullptr, true);
		}
	}
}

struct SectionDef {
	const char *title;
	const char *heading;
	const char *subtitle;
	const char *card1_title;
	std::vector<const char *> card1;
	const char *card2_title;
	std::vector<const char *> card2;
	bool credits;
};

const std::vector<SectionDef> &sections()
{
	static const std::vector<SectionDef> defs = {
		{
			"Home",
			"LuaCraft",
			"Android client for Luanti " VERSION_STRING,
			"A new native interface",
			{
				"This main menu is drawn by the engine in C++, not by Lua formspecs.",
				"Monochrome theme, background screenshots and smooth fade transitions.",
				"The game, mods and in-game formspecs still use Lua.",
			},
			"Prototype",
			{
				"This is the first native screen of the new interface.",
				"The other screens are migrated one by one.",
				"Use the button below to reach all current features in the classic menu.",
			},
			false,
		},
		{
			"Multiplayer",
			"Multiplayer",
			"Join public servers or connect directly by address.",
			"Server browser",
			{
				"Favorites, public and incompatible server lists.",
				"Ping, players, game and mods icons.",
				"Search filters and server description.",
			},
			"Direct connect",
			{
				"Server address, port, player name and password.",
				"Login or register on the server.",
				"Open the server website and player list.",
			},
			false,
		},
		{
			"Solo & Hosting",
			"Solo & Hosting",
			"Pick a world, adjust options and start or host a game.",
			"Worlds",
			{
				"List of your local worlds.",
				"Delete a world, select mods or create a new world.",
				"Creative mode, damage and host server options.",
			},
			"Play or host",
			{
				"Start a solo game or host a server.",
				"Choose the game with the game bar.",
				"Name and port settings when hosting.",
			},
			false,
		},
		{
			"Content & Mods",
			"Content & Mods",
			"Install games, mods and texture packs.",
			"Installed content",
			{
				"Games, mods and texture packs.",
				"Details, screenshot and dependencies.",
				"Enable, reorder, rename, update or uninstall.",
			},
			"ContentDB",
			{
				"Browse online content.",
				"Install games, mods and texture packs from ContentDB.",
			},
			false,
		},
		{
			"About & Credits",
			"About & Credits",
			"Android client based on Luanti " VERSION_STRING ".",
			"Background screenshots",
			{},
			nullptr,
			{},
			true,
		},
	};
	return defs;
}

} // anonymous namespace

GUILuantiPlusMenu::GUILuantiPlusMenu(gui::IGUIEnvironment *env,
		gui::IGUIElement *parent, s32 id, IMenuManager *menumgr,
		std::function<void()> on_close) :
	GUIModalMenu(env, parent, id, menumgr),
	m_on_close(std::move(on_close))
{
	m_start_ms = porting::getTimeMs();
	m_fade_start_ms = m_start_ms;
}

void GUILuantiPlusMenu::regenerateGui(v2u32 screensize)
{
	DesiredRect = core::rect<s32>(0, 0, (s32)screensize.X, (s32)screensize.Y);
	recalculateAbsolutePosition(false);
	computeLayout(screensize);
}

void GUILuantiPlusMenu::computeLayout(v2u32 screensize)
{
	m_layout.screensize = screensize;
	const f32 W = (f32)screensize.X;
	const f32 H = (f32)screensize.Y;
	const f32 u = std::min(W / 18.4f, H / 10.3f);
	m_layout.u = u;
	m_layout.ox = 0;
	m_layout.oy = (s32)std::max(0.0f, (H - 10.3f * u) * 0.5f);

	const auto &defs = sections();
	m_layout.titles.clear();
	const unsigned int tpx = fontPx(u, 1.28f);
	const s32 max_tw = (s32)(4.20f * u) - (s32)(0.50f * u);
	for (size_t i = 0; i < defs.size(); i++) {
		const s32 tw = std::min((s32)textWidth(defs[i].title, tpx, true),
				max_tw);
		const s32 x = m_layout.ox + (s32)(0.30f * u);
		const s32 y = m_layout.oy + (s32)((2.10f + (f32)i * 0.96f) * u);
		m_layout.titles.emplace_back(x, y - (s32)(0.10f * u),
				x + tw + (s32)(0.52f * u), y + (s32)(0.60f * u));
	}

	m_layout.settings = core::rect<s32>(
			m_layout.ox + (s32)(0.44f * u),
			m_layout.oy + (s32)(8.78f * u),
			m_layout.ox + (s32)(2.74f * u),
			m_layout.oy + (s32)(9.44f * u));

	const s32 cx = m_layout.ox + (s32)(4.72f * u);
	const s32 cy = m_layout.oy + (s32)(0.42f * u);
	m_layout.content = core::rect<s32>(cx, cy,
			(s32)W - (s32)(0.45f * u), cy + (s32)(8.4f * u));

	const unsigned int bpx = fontPx(u, 0.95f);
	s32 bw = (s32)textWidth("Open classic menu (temporary)", bpx, true) +
			(s32)(0.9f * u);
	bw = std::max<s32>(bw, (s32)(3.2f * u));
	m_layout.classic = core::rect<s32>(cx, cy + (s32)(6.30f * u),
			cx + bw, cy + (s32)(7.02f * u));
}

video::ITexture *GUILuantiPlusMenu::packTexture(video::IVideoDriver *driver,
		const char *name)
{
	const std::string path = porting::path_share + DIR_DELIM + "textures" +
			DIR_DELIM + "base" + DIR_DELIM + "pack" + DIR_DELIM + name;
	video::ITexture *tex = driver->getTexture(path.c_str());
	if (!tex)
		warningstream << "LuaCraft menu: could not load " << path << std::endl;
	return tex;
}

void GUILuantiPlusMenu::loadAssets(video::IVideoDriver *driver)
{
	m_assets_loaded = true;
	m_logo_tex = packTexture(driver, "lp_logo.png");
	m_card_tex = packTexture(driver, "lp_card.png");
	m_btn_ghost = packTexture(driver, "lp_btn_ghost.png");
	m_btn_ghost_hover = packTexture(driver, "lp_btn_ghost_hover.png");
	m_btn_ghost_pressed = packTexture(driver, "lp_btn_ghost_pressed.png");
	m_btn_primary = packTexture(driver, "lp_btn_primary.png");
	m_btn_primary_hover = packTexture(driver, "lp_btn_primary_hover.png");
	m_btn_primary_pressed = packTexture(driver, "lp_btn_primary_pressed.png");
}

void GUILuantiPlusMenu::refreshBackground(video::IVideoDriver *driver)
{
	const u32 count = (u32)(sizeof(BG_FILES) / sizeof(BG_FILES[0]));
	u32 idx = g_settings->getU16("lp_bg_index");
	if (idx >= count)
		idx = 0;
	if (idx != m_bg_index || m_bg_name != BG_FILES[idx] || !m_bg_tex) {
		m_bg_index = idx;
		m_bg_name = BG_FILES[idx];
		m_bg_tex = packTexture(driver, BG_FILES[idx]);
	}
}

void GUILuantiPlusMenu::switchSection(int section)
{
	if (section < 0 || section >= (int)sections().size() || section == m_section)
		return;
	m_section = section;
	m_fade_start_ms = porting::getTimeMs();
}

void GUILuantiPlusMenu::closeNativeMenu()
{
	if (m_on_close)
		m_on_close();
	// deletingMenu() restores visibility and focus of the classic menu below.
	quitMenu();
}

void GUILuantiPlusMenu::drawMenu()
{
	video::IVideoDriver *driver = Environment->getVideoDriver();
	if (!driver)
		return;
	const v2u32 screensize = driver->getScreenSize();
	if (m_layout.screensize != screensize)
		computeLayout(screensize);
	if (!m_assets_loaded)
		loadAssets(driver);
	refreshBackground(driver);

	const u64 now = porting::getTimeMs();
	drawBackground(driver, now);
	drawChrome(driver, now);
	drawContent(driver, now);
	drawFade(driver, now);
}

void GUILuantiPlusMenu::drawBackground(video::IVideoDriver *driver, u64 now)
{
	const v2u32 screensize = m_layout.screensize;
	const core::rect<s32> full(0, 0, (s32)screensize.X, (s32)screensize.Y);

	if (m_bg_tex) {
		const core::dimension2d<u32> srcsize = m_bg_tex->getOriginalSize();
		const float screen_ratio =
				(float)screensize.X / (float)std::max<u32>(screensize.Y, 1);
		const float image_ratio =
				(float)srcsize.Width / (float)std::max<u32>(srcsize.Height, 1);
		float crop_w, crop_h;
		if (image_ratio > screen_ratio) {
			crop_h = (float)srcsize.Height;
			crop_w = crop_h * screen_ratio;
		} else {
			crop_w = (float)srcsize.Width;
			crop_h = crop_w / screen_ratio;
		}
		// Slow zoom in and out loop, 24 s period (same as the loading screen).
		const float t = (float)((now - m_start_ms) / 1000.0);
		const float zoom = 1.12f + 0.12f *
				(0.5f - 0.5f * cosf(2.0f * 3.14159265f * fmodf(t, 24.0f) / 24.0f));
		const float half_w = crop_w / zoom * 0.5f;
		const float half_h = crop_h / zoom * 0.5f;
		const float cx = srcsize.Width * 0.5f;
		const float cy = srcsize.Height * 0.5f;
		core::rect<s32> srcrect((s32)(cx - half_w), (s32)(cy - half_h),
				(s32)(cx + half_w), (s32)(cy + half_h));
		draw2DImageFilterScaled(driver, m_bg_tex, full, srcrect,
				nullptr, nullptr, true);
	} else {
		driver->draw2DRectangle(video::SColor(255, 5, 5, 5), full);
	}

	// Dark veil for readability, then a softer veil behind the left titles.
	driver->draw2DRectangle(video::SColor(166, 5, 5, 5), full, &full);
	const core::rect<s32> left(0, 0,
			m_layout.ox + (s32)(4.3f * m_layout.u), (s32)screensize.Y);
	driver->draw2DRectangle(video::SColor(89, 5, 5, 5), left, &full);
}

void GUILuantiPlusMenu::drawChrome(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const auto &defs = sections();
	const f32 u = m_layout.u;
	const s32 ox = m_layout.ox, oy = m_layout.oy;
	const core::rect<s32> clip(0, 0, (s32)m_layout.screensize.X,
			(s32)m_layout.screensize.Y);

	// Brand
	if (m_logo_tex) {
		const core::dimension2d<u32> ts = m_logo_tex->getOriginalSize();
		const core::rect<s32> logo(ox + (s32)(0.36f * u), oy + (s32)(0.46f * u),
				ox + (s32)(1.10f * u), oy + (s32)(1.20f * u));
		driver->draw2DImage(m_logo_tex, logo,
				core::rect<s32>(0, 0, ts.Width, ts.Height), &clip, nullptr, true);
	}
	drawString(driver, &clip, "LuaCraft", ox + (s32)(1.22f * u),
			oy + (s32)(0.42f * u), fontPx(u, 1.7f), true, COL_TITLE, true);
	drawString(driver, &clip, "ANDROID CLIENT", ox + (s32)(1.24f * u),
			oy + (s32)(1.00f * u), fontPx(u, 0.56f), true,
			video::SColor(255, 176, 176, 176), true);

	// Independent section titles on the left, no frame.
	const unsigned int tpx = fontPx(u, 1.28f);
	for (size_t i = 0; i < defs.size() && i < m_layout.titles.size(); i++) {
		const bool active = (int)i == m_section;
		const bool hover = m_layout.titles[i].isPointInside(m_pointer);
		const s32 ty = oy + (s32)((2.10f + (f32)i * 0.96f) * u);
		if (active) {
			const core::rect<s32> bar(
					ox + (s32)(0.32f * u), ty + (s32)(0.14f * u),
					ox + (s32)(0.375f * u), ty + (s32)(0.66f * u));
			driver->draw2DRectangle(COL_TITLE, bar, &clip);
		}
		video::SColor col = active ? COL_TITLE :
				(hover ? video::SColor(255, 208, 208, 208) : COL_INACTIVE);
		drawString(driver, &clip, defs[i].title, ox + (s32)(0.50f * u), ty,
				tpx, true, col, true);
	}

	// Settings button (opens the classic menu for now).
	const bool s_hover = m_layout.settings.isPointInside(m_pointer);
	drawNine(driver, s_hover ? m_btn_ghost_hover : m_btn_ghost,
			m_layout.settings, 10, &clip, u);
	drawStringCentered(driver, &clip, "Settings", m_layout.settings,
			fontPx(u, 0.95f), true, COL_BTN_TEXT, false);

	// Footer
	drawString(driver, &clip,
			std::string("LuaCraft 0.1  -  Luanti ") + VERSION_STRING,
			ox + (s32)(0.46f * u), oy + (s32)(9.66f * u),
			fontPx(u, 0.62f), false, video::SColor(255, 138, 138, 138), true);
	const u32 bg_count = (u32)(sizeof(BG_TITLES) / sizeof(BG_TITLES[0]));
	const u32 bg_idx = m_bg_index < bg_count ? m_bg_index : 0;
	drawString(driver, &clip, std::string("Background: ") + BG_TITLES[bg_idx],
			ox + (s32)(0.46f * u), oy + (s32)(10.0f * u),
			fontPx(u, 0.56f), false, video::SColor(255, 158, 158, 158), true);
}

void GUILuantiPlusMenu::drawContent(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const auto &defs = sections();
	const int idx = std::clamp(m_section, 0, (int)defs.size() - 1);
	const SectionDef &def = defs[idx];
	const f32 u = m_layout.u;
	const s32 ox = m_layout.ox, oy = m_layout.oy;
	const core::rect<s32> clip(0, 0, (s32)m_layout.screensize.X,
			(s32)m_layout.screensize.Y);
	const s32 cx = ox + (s32)(4.72f * u);
	const s32 cy = oy + (s32)(0.42f * u);
	const s32 cw = (s32)m_layout.screensize.X - cx - (s32)(0.45f * u);

	drawString(driver, &clip, def.heading, cx, cy + (s32)(0.12f * u),
			fontPx(u, 2.0f), true, COL_TITLE, true);
	drawString(driver, &clip, def.subtitle, cx + (s32)(0.02f * u),
			cy + (s32)(0.84f * u), fontPx(u, 0.84f), false, COL_MUTED, true);
	driver->draw2DRectangle(COL_LINE,
			core::rect<s32>(cx, cy + (s32)(1.32f * u), cx + cw,
					cy + (s32)(1.32f * u) + std::max<s32>(1, (s32)(0.014f * u))),
			&clip);

	const s32 card_y = cy + (s32)(1.54f * u);
	const s32 card_h = (s32)(4.50f * u);
	const s32 gap = (s32)(0.22f * u);

	auto drawCard = [&](s32 x, s32 w, const char *title,
			const std::vector<const char *> &lines) {
		const core::rect<s32> r(x, card_y, x + w, card_y + card_h);
		drawNine(driver, m_card_tex, r, 16, &clip, u);
		const s32 tx = x + (s32)(0.28f * u);
		drawString(driver, &clip, title, tx, card_y + (s32)(0.22f * u),
				fontPx(u, 1.12f), true, COL_TITLE, true);
		const unsigned int bpx = fontPx(u, 0.80f);
		const s32 maxw = w - (s32)(0.56f * u);
		s32 ly = card_y + (s32)(0.92f * u);
		const s32 step = (s32)(bpx * 1.55f);
		for (const char *raw : lines) {
			const std::string text = std::string("- ") + raw;
			for (const std::string &ln : wrapText(text, bpx, false, maxw)) {
				if (ly + step > card_y + card_h - (s32)(0.18f * u))
					break;
				drawString(driver, &clip, ln, tx, ly, bpx, false, COL_BODY, true);
				ly += step;
			}
			ly += (s32)(step * 0.35f);
		}
	};

	if (def.credits) {
		const core::rect<s32> r(cx, card_y, cx + cw, card_y + card_h);
		drawNine(driver, m_card_tex, r, 16, &clip, u);
		const s32 tx = cx + (s32)(0.28f * u);
		drawString(driver, &clip, "Background screenshots", tx,
				card_y + (s32)(0.22f * u), fontPx(u, 1.12f), true, COL_TITLE, true);
		const unsigned int bpx = fontPx(u, 0.74f);
		const s32 maxw = cw - (s32)(0.56f * u);
		s32 ly = card_y + (s32)(0.88f * u);
		const s32 step = (s32)(bpx * 1.5f);
		const u32 bg_count = (u32)(sizeof(BG_CREDIT_LINES) / sizeof(BG_CREDIT_LINES[0]));
		for (u32 i = 0; i <= bg_count + 2; i++) {
			std::string text;
			if (i < bg_count) {
				text = BG_CREDIT_LINES[i];
			} else if (i == bg_count) {
				ly += (s32)(step * 0.5f);
				text = "Images modified: grayscale, cropped, resized.";
			} else if (i == bg_count + 1) {
				text = "LuaCraft is an unofficial project, not affiliated with the Luanti team.";
			} else {
				break;
			}
			if (i == bg_count + 2)
				break;
			for (const std::string &ln : wrapText(text, bpx, false, maxw)) {
				if (ly + step > card_y + card_h - (s32)(0.12f * u))
					break;
				drawString(driver, &clip, ln, tx, ly, bpx, false, COL_BODY, true);
				ly += step;
			}
		}
	} else {
		const s32 w1 = (s32)((cw - gap) * 0.56f);
		const s32 w2 = cw - gap - w1;
		drawCard(cx, w1, def.card1_title, def.card1);
		if (def.card2_title)
			drawCard(cx + w1 + gap, w2, def.card2_title, def.card2);
	}

	// Primary button: temporarily return to the classic Lua menu.
	const bool hover = m_layout.classic.isPointInside(m_pointer);
	drawNine(driver, hover ? m_btn_primary_hover : m_btn_primary,
			m_layout.classic, 10, &clip, u);
	drawStringCentered(driver, &clip, "Open classic menu (temporary)",
			m_layout.classic, fontPx(u, 0.95f), true,
			video::SColor(255, 5, 5, 5), false);
}

void GUILuantiPlusMenu::drawFade(video::IVideoDriver *driver, u64 now)
{
	const u64 elapsed_ms = now > m_fade_start_ms ? now - m_fade_start_ms : 0;
	const float duration = 0.26f;
	if (elapsed_ms >= (u64)(duration * 1000.0f))
		return;
	float k = 1.0f - (float)elapsed_ms / 1000.0f / duration;
	k = std::clamp(k, 0.0f, 1.0f);
	const int alpha = (int)(k * 255.0f + 0.5f);
	if (alpha <= 0)
		return;
	const core::rect<s32> full(0, 0, (s32)m_layout.screensize.X,
			(s32)m_layout.screensize.Y);
	driver->draw2DRectangle(video::SColor(alpha, 5, 5, 5), full, &full);
}

bool GUILuantiPlusMenu::OnEvent(const SEvent &event)
{
	if (event.EventType == EET_MOUSE_INPUT_EVENT) {
		const auto ev = event.MouseInput.Event;
		const v2s32 pos(event.MouseInput.X, event.MouseInput.Y);
		if (ev == EMIE_LMOUSE_PRESSED_DOWN) {
			for (size_t i = 0; i < m_layout.titles.size(); i++) {
				if (m_layout.titles[i].isPointInside(pos)) {
					switchSection((int)i);
					return true;
				}
			}
			if (m_layout.classic.isPointInside(pos) ||
					m_layout.settings.isPointInside(pos)) {
				closeNativeMenu();
				return true;
			}
			return true;
		}
		if (ev == EMIE_MOUSE_MOVED || ev == EMIE_LMOUSE_LEFT_UP) {
			return true;
		}
	}

	if (event.EventType == EET_KEY_INPUT_EVENT && event.KeyInput.PressedDown) {
		if (event.KeyInput.Key == KEY_ESCAPE) {
			if (m_section != 0)
				switchSection(0);
			return true;
		}
	}

	if (event.EventType == EET_GUI_EVENT) {
		if (event.GUIEvent.EventType == gui::EGET_ELEMENT_FOCUS_LOST &&
				isVisible()) {
			if (!canTakeFocus(event.GUIEvent.Element))
				return true;
		}
	}

	return Parent != nullptr && Parent->OnEvent(event);
}
