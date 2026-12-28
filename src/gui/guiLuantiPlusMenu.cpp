// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Native monochrome main menu (C++ / Irrlicht 2D).
// Background screenshots: Wikimedia Commons, CC BY-SA 3.0 / 4.0 (see README).

#include "guiLuantiPlusMenu.h"
#include "client/fontengine.h"
#include "client/guiscalingfilter.h"
#include "client/renderingengine.h"
#include "gui/lpShots.h"
#include "config.h"
#include "filesys.h"
#include "gettext.h"
#include "irrString.h"
#include "porting.h"
#ifdef __ANDROID__
#include "porting_android.h"
#endif
#include "settings.h"
#include "util/numeric.h"

#include <IGUIEnvironment.h>
#include <IGUIFont.h>
#include <IVideoDriver.h>
#include <json/json.h>

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <cstdlib>
#include <cmath>
#include <cstdio>
#include <memory>
#include <sstream>
#include <string>
#include <vector>

namespace {

const video::SColor COL_TITLE(255, 255, 255, 255);
const video::SColor COL_MUTED(255, 154, 154, 154);
const video::SColor COL_FAINT(255, 122, 122, 122);
const video::SColor COL_BODY(255, 184, 184, 184);
const video::SColor COL_LINE(255, 30, 30, 30);
const video::SColor COL_INACTIVE(255, 160, 160, 160);
const video::SColor COL_BTN_TEXT(255, 214, 214, 214);
const video::SColor COL_ROW_SEL(44, 255, 255, 255);
const video::SColor COL_ROW_LINE(255, 34, 34, 34);

// Short helper: translate a native menu string.
inline std::string T(const char *s)
{
	return strgettext(s);
}

f32 lpUiScale()
{
	f32 s = g_settings->getFloat("lp_ui_scale", 0.7f, 1.4f);
	if (!(s > 0.0f))
		s = 1.0f;
	return std::clamp(s, 0.7f, 1.4f);
}

unsigned int fontPx(f32 u, f32 mult)
{
	// LuaCraft: make small UI text easier to read on phones, while leaving
	// the large headings unchanged.
	f32 boost = 1.0f;
	if (mult < 1.2f)
		boost = 1.0f + 0.30f * (1.2f - mult) / 1.2f + 0.04f;
	// Interface scale: headings grow less so they stay in their boxes.
	f32 scale = lpUiScale();
	if (mult >= 1.9f)
		scale = 1.0f + (scale - 1.0f) * 0.40f;
	return (unsigned int)std::max(9.0f, u * 0.345f * mult * boost * scale);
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

unsigned int textHeight(const std::string &text, unsigned int px, bool bold)
{
	gui::IGUIFont *font = getFontPx(px, bold);
	if (!font)
		return 0;
	return font->getDimension(utf8_to_wide(text).c_str()).Height;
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

void drawStringRight(video::IVideoDriver *driver, const core::rect<s32> *clip,
		const std::string &text, s32 right_x, s32 y, unsigned int px, bool bold,
		video::SColor color, bool shadow = true)
{
	const unsigned int w = textWidth(text, px, bold);
	drawString(driver, clip, text, right_x - (s32)w, y, px, bold, color, shadow);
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
	if (maxw < 1)
		return out;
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

std::string trimStr(const std::string &s)
{
	size_t a = 0, b = s.size();
	while (a < b && std::isspace((unsigned char)s[a]))
		a++;
	while (b > a && std::isspace((unsigned char)s[b - 1]))
		b--;
	return s.substr(a, b - a);
}

std::string jsonStr(const Json::Value &v, const char *key, const std::string &def = "")
{
	if (!v.isObject())
		return def;
	const Json::Value &f = v[key];
	if (f.isString())
		return f.asString();
	if (f.isNumeric())
		return std::to_string(f.asInt64());
	return def;
}

int jsonInt(const Json::Value &v, const char *key, int def = 0)
{
	if (!v.isObject())
		return def;
	const Json::Value &f = v[key];
	if (f.isNumeric())
		return f.asInt();
	if (f.isString())
		return (int)std::strtol(f.asString().c_str(), nullptr, 10);
	return def;
}

bool jsonBool(const Json::Value &v, const char *key, bool def = false)
{
	if (!v.isObject())
		return def;
	const Json::Value &f = v[key];
	if (f.isBool())
		return f.asBool();
	if (f.isNumeric())
		return f.asInt() != 0;
	return def;
}

bool parseJson(const std::string &text, Json::Value &out)
{
	if (text.empty())
		return false;
	Json::CharReaderBuilder builder;
	builder["collectComments"] = false;
	std::istringstream iss(text);
	std::string errs;
	return Json::parseFromStream(builder, iss, &out, &errs);
}

std::string toJson(const Json::Value &v)
{
	Json::StreamWriterBuilder builder;
	builder["indentation"] = "";
	return Json::writeString(builder, v);
}

struct SectionDef {
	std::string title;
	std::string heading;
	std::string subtitle;
	std::string card1_title;
	std::vector<std::string> card1;
	std::string card2_title;
	std::vector<std::string> card2;
	bool credits;
};

// Rebuilt on every call so the titles follow the selected language.
std::vector<SectionDef> sections()
{
	return {
		{
			T("Home"),
			"LuaCraft",
			T("Android client for Luanti") + " " VERSION_STRING,
			T("A new native interface"),
			{
				T("This main menu is drawn by the engine in C++, not by Lua formspecs."),
				T("Monochrome theme, background screenshots and smooth fade transitions."),
				T("The game, mods and in-game formspecs still use Lua."),
			},
			T("Prototype"),
			{
				T("Multiplayer, Solo & Hosting and Content & Mods now work natively."),
				T("Settings and the ContentDB browser open from here; the classic menu stays available."),
				T("The classic Lua menu stays available at any time."),
			},
			false,
		},
		{
			T("Multiplayer"),
			T("Multiplayer"),
			T("Join public servers or connect directly by address."),
			"", {}, "", {}, false,
		},
		{
			T("Solo & Hosting"),
			T("Solo & Hosting"),
			T("Pick a world, adjust options and start or host a game."),
			"", {}, "", {}, false,
		},
		{
			T("Content & Mods"),
			T("Content & Mods"),
			T("Install games, mods and texture packs."),
			"", {}, "", {}, false,
		},
		{
			T("About & Credits"),
			T("About & Credits"),
			T("Android client based on Luanti") + " " VERSION_STRING ".",
			T("Background screenshots"),
			{},
			"",
			{},
			true,
		},
	};
}

} // anonymous namespace

GUILuantiPlusMenu::GUILuantiPlusMenu(gui::IGUIEnvironment *env,
		gui::IGUIElement *parent, s32 id, IMenuManager *menumgr,
		std::function<void()> on_close, LuaCall lua_call) :
	GUIModalMenu(env, parent, id, menumgr),
	m_lua(std::move(lua_call)),
	m_on_close(std::move(on_close))
{
	m_start_ms = porting::getTimeMs();
	m_fade_start_ms = m_start_ms;
	m_content_anim_ms = 0;
	m_title_anim_ms = 0;
	for (std::string &v : m_field_values)
		v.clear();
}

void GUILuantiPlusMenu::regenerateGui(v2u32 screensize)
{
	DesiredRect = core::rect<s32>(0, 0, (s32)screensize.X, (s32)screensize.Y);
	recalculateAbsolutePosition(false);
	computeLayout(screensize);
}

bool GUILuantiPlusMenu::callLua(const std::string &func, const std::string &argjson,
		std::string *result)
{
	if (!m_lua)
		return false;
	std::string out = m_lua(func, argjson);
	if (result)
		*result = out;
	return true;
}

void GUILuantiPlusMenu::showNotice(const std::string &text)
{
	m_notice = text;
	m_notice_until = porting::getTimeMs() + 3000;
}

int GUILuantiPlusMenu::rowCount() const
{
	if (m_confirm != Confirm::None || m_new_world)
		return 0;
	if (m_section == 1)
		return (int)m_server_view.size();
	if (m_section == 2)
		return (int)m_worlds.size();
	if (m_section == 3)
		return (int)m_pkgs.size();
	return 0;
}

void GUILuantiPlusMenu::clampScroll(v2u32 screensize)
{
	(void)screensize;
	if (rowCount() <= 0 || m_layout.list.getHeight() <= 0) {
		m_scroll_px = 0.0f;
		return;
	}
	const f32 pad = 0.10f * m_layout.u;
	const f32 inner_h = (f32)m_layout.list.getHeight() - 2.0f * pad;
	const f32 total = (f32)rowCount() * (f32)m_row_h;
	const f32 max_scroll = std::max(0.0f, total - inner_h);
	m_scroll_px = std::clamp(m_scroll_px, 0.0f, max_scroll);
}

void GUILuantiPlusMenu::addButton(const std::string &id, const std::string &label,
		bool primary, bool small, s32 x, s32 y, s32 h, s32 *next_x)
{
	const unsigned int fpx = fontPx(m_layout.u, small ? 0.74f : 0.86f);
	s32 w = (s32)textWidth(label, fpx, true) + (s32)(0.95f * m_layout.u);
	w = std::max<s32>(w, (s32)((small ? 1.40f : 2.00f) * m_layout.u));
	Button b;
	b.id = id;
	b.label = label;
	b.primary = primary;
	b.small = small;
	b.rect = core::rect<s32>(x, y, x + w, y + h);
	m_layout.buttons.push_back(b);
	if (next_x)
		*next_x = x + w + (s32)(0.22f * m_layout.u);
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
	const s32 max_tw = (s32)(4.20f * u) - (s32)(0.62f * u);
	for (size_t i = 0; i < defs.size(); i++) {
		const s32 tw = std::min((s32)textWidth(defs[i].title, tpx, true), max_tw);
		const s32 x = m_layout.ox + (s32)(0.30f * u);
		const s32 y = m_layout.oy + (s32)((2.02f + (f32)i * 1.00f) * u);
		m_layout.titles.emplace_back(x, y - (s32)(0.10f * u),
				x + tw + (s32)(0.52f * u), y + (s32)(0.64f * u));
	}

	m_layout.settings = core::rect<s32>(
			m_layout.ox + (s32)(0.44f * u),
			m_layout.oy + (s32)(8.78f * u),
			m_layout.ox + (s32)(2.90f * u),
			m_layout.oy + (s32)(9.44f * u));

	const s32 cx = m_layout.ox + (s32)(4.72f * u);
	const s32 cy = m_layout.oy + (s32)(0.42f * u);
	m_layout.content = core::rect<s32>(cx, cy,
			(s32)W - (s32)(0.45f * u), cy + (s32)(8.4f * u));
	const s32 cw = m_layout.content.getWidth();

	const unsigned int bpx = fontPx(u, 0.96f);
	s32 bw = (s32)textWidth(T("Open classic menu (temporary)"), bpx, true) +
			(s32)(0.9f * u);
	bw = std::max<s32>(bw, (s32)(3.2f * u));
	m_layout.classic = core::rect<s32>(cx, cy + (s32)(6.46f * u),
			cx + bw, cy + (s32)(7.18f * u));

	m_layout.buttons.clear();
	for (auto &r : m_layout.field_label)
		r = core::rect<s32>(0, 0, 0, 0);
	for (auto &r : m_layout.field_box)
		r = core::rect<s32>(0, 0, 0, 0);
	m_layout.list = core::rect<s32>(0, 0, 0, 0);
	m_layout.details = core::rect<s32>(0, 0, 0, 0);
	m_layout.overlay = core::rect<s32>(0, 0, 0, 0);
	m_layout.overlay_sub = core::rect<s32>(0, 0, 0, 0);
	m_layout.notice_y = 0;
	m_row_h = (f32)std::max<s32>((s32)(0.78f * u), 36);

	const s32 gap = (s32)(0.22f * u);

	if ((m_section == 0 || m_section == 4) && m_confirm == Confirm::None &&
			!m_new_world) {
		const bool hot = (m_update_state == "available" ||
				m_update_state == "ready" || m_update_state == "permission");
		addButton("update", updateButtonLabel(), hot, false,
				m_layout.classic.LowerRightCorner.X + gap,
				cy + (s32)(6.46f * u), (s32)(0.72f * u));
	}

	if (m_confirm != Confirm::None) {
		// Confirmation overlay (delete world / uninstall package).
		const s32 ow = (s32)(7.0f * u), oh = (s32)(2.65f * u);
		m_layout.overlay = core::rect<s32>((s32)((W - ow) / 2),
				(s32)((H - oh) / 2), (s32)((W + ow) / 2), (s32)((H + oh) / 2));
		const s32 bh = (s32)(0.70f * u);
		const s32 by = m_layout.overlay.LowerRightCorner.Y - bh - (s32)(0.34f * u);
		const std::string confirm_label =
				(m_confirm == Confirm::DeleteWorld) ? T("Delete") : T("Uninstall");
		const unsigned int fpx = fontPx(u, 0.90f);
		const s32 w_confirm = std::max<s32>((s32)(2.0f * u),
				(s32)textWidth(confirm_label, fpx, true) + (s32)(0.95f * u));
		const s32 w_cancel = std::max<s32>((s32)(2.0f * u),
				(s32)textWidth(T("Cancel"), fpx, true) + (s32)(0.95f * u));
		s32 bx = m_layout.overlay.LowerRightCorner.X - (s32)(0.34f * u) -
				w_confirm;
		Button b;
		b.id = "ov_confirm";
		b.label = confirm_label;
		b.primary = true;
		b.rect = core::rect<s32>(bx, by, bx + w_confirm, by + bh);
		m_layout.buttons.push_back(b);
		bx -= w_cancel + gap;
		b.id = "ov_cancel";
		b.label = T("Cancel");
		b.primary = false;
		b.rect = core::rect<s32>(bx, by, bx + w_cancel, by + bh);
		m_layout.buttons.push_back(b);
	} else if (m_new_world) {
		// New world overlay.
		const s32 ow = (s32)(7.6f * u), oh = (s32)(4.0f * u);
		m_layout.overlay = core::rect<s32>((s32)((W - ow) / 2),
				(s32)((H - oh) / 2), (s32)((W + ow) / 2), (s32)((H + oh) / 2));
		const core::rect<s32> &ov = m_layout.overlay;
		const s32 pad = (s32)(0.42f * u);
		core::rect<s32> fb(ov.UpperLeftCorner.X + pad,
				ov.UpperLeftCorner.Y + (s32)(1.32f * u),
				ov.LowerRightCorner.X - pad,
				ov.UpperLeftCorner.Y + (s32)(1.98f * u));
		m_layout.field_box[(int)Field::NewWorldName] = fb;
		m_layout.field_label[(int)Field::NewWorldName] =
				core::rect<s32>(fb.UpperLeftCorner.X,
						ov.UpperLeftCorner.Y + (s32)(1.00f * u),
						fb.UpperLeftCorner.X + (s32)(2.4f * u),
						ov.UpperLeftCorner.Y + (s32)(1.28f * u));
		const s32 gy = ov.UpperLeftCorner.Y + (s32)(2.48f * u);
		m_layout.overlay_sub = core::rect<s32>(ov.UpperLeftCorner.X + pad, gy,
				ov.LowerRightCorner.X - pad, gy + (s32)(0.62f * u));
		const s32 sq = (s32)(0.62f * u);
		s32 bx = ov.LowerRightCorner.X - pad - sq;
		Button b;
		b.id = "ov_game_next";
		b.label = ">";
		b.small = true;
		b.rect = core::rect<s32>(bx, gy, bx + sq, gy + sq);
		m_layout.buttons.push_back(b);
		bx -= sq + (s32)(0.10f * u);
		b.id = "ov_game_prev";
		b.label = "<";
		b.rect = core::rect<s32>(bx, gy, bx + sq, gy + sq);
		m_layout.buttons.push_back(b);
		const s32 bh = (s32)(0.70f * u);
		const s32 by = ov.LowerRightCorner.Y - bh - (s32)(0.34f * u);
		const unsigned int fpx = fontPx(u, 0.90f);
		const s32 w_create = std::max<s32>((s32)(2.0f * u),
				(s32)textWidth(T("Create"), fpx, true) + (s32)(0.95f * u));
		const s32 w_cancel = std::max<s32>((s32)(2.0f * u),
				(s32)textWidth(T("Cancel"), fpx, true) + (s32)(0.95f * u));
		bx = ov.LowerRightCorner.X - (s32)(0.34f * u) - w_create;
		b.id = "ov_create";
		b.label = T("Create");
		b.primary = true;
		b.small = false;
		b.rect = core::rect<s32>(bx, by, bx + w_create, by + bh);
		m_layout.buttons.push_back(b);
		bx -= w_cancel + gap;
		b.id = "ov_cancel";
		b.label = T("Cancel");
		b.primary = false;
		b.rect = core::rect<s32>(bx, by, bx + w_cancel, by + bh);
		m_layout.buttons.push_back(b);
	} else if (m_section == 1) {
		// Multiplayer: search row, server list, description panel, fields.
		const s32 search_w = std::min<s32>((s32)(6.6f * u),
				(s32)(cw * 0.56f));
		const s32 search_y = cy + (s32)(1.30f * u);
		m_layout.field_box[(int)Field::Search] = core::rect<s32>(cx, search_y,
				cx + search_w, search_y + (s32)(0.54f * u));
		m_layout.list = core::rect<s32>(cx, cy + (s32)(1.98f * u), cx + cw,
				cy + (s32)(5.62f * u));
		m_layout.details = core::rect<s32>(cx, cy + (s32)(5.68f * u), cx + cw,
				cy + (s32)(6.54f * u));
		// Account selector when the server has several saved accounts.
		{
			const int sport = (int)std::strtol(
					m_field_values[(int)Field::Port].c_str(), nullptr, 10);
			auto it = m_saved_logins.find(savedLoginKey(
					m_field_values[(int)Field::Address], sport > 0 ? sport : 30000));
			if (m_remember_password && it != m_saved_logins.end() &&
					it->second.accounts.size() > 1) {
				const int n = (int)it->second.accounts.size();
				const int cur = std::clamp(it->second.current, 0, n - 1);
				addButton("account", T("Account") + " " + std::to_string(cur + 1) +
						"/" + std::to_string(n), false, true,
						cx + search_w + gap, search_y, (s32)(0.54f * u));
			}
		}
		const f32 gy = cy + (f32)(6.88f * u);
		const f32 tight = cy + (f32)(6.60f * u);
		const f32 fh = 0.56f * u;
		const s32 avail = cw - 3 * gap;
		const f32 fr[4] = {0.24f, 0.34f, 0.15f, 0.27f};
		const Field fs[4] = {Field::Name, Field::Address, Field::Port, Field::Password};
		f32 fx = (f32)cx;
		for (int i = 0; i < 4; i++) {
			const s32 fw = (s32)(avail * fr[i]);
			m_layout.field_label[(int)fs[i]] = core::rect<s32>((s32)fx,
					(s32)tight, (s32)fx + fw, (s32)tight + (s32)(0.26f * u));
			m_layout.field_box[(int)fs[i]] = core::rect<s32>((s32)fx, (s32)gy,
					(s32)fx + fw, (s32)(gy + fh));
			fx += fw + gap;
		}
		const s32 by = cy + (s32)(7.56f * u);
		const s32 bh = (s32)(0.70f * u);
		m_layout.notice_y = by - (s32)(0.40f * u);
		s32 bx = cx;
		addButton("join", T("Join"), true, false, bx, by, bh, &bx);
		const bool is_fav = (m_sel_server >= 0 &&
				m_sel_server < (int)m_servers.size()) ?
				m_servers[m_sel_server].favorite : false;
		addButton("favorite", T(is_fav ? "Remove favorite" : "Add favorite"), false,
				false, bx, by, bh, &bx);
		addButton("refresh", T("Refresh"), false, false, bx, by, bh, &bx);
		addButton("remember", T(m_remember_password ? "Remember: ON" : "Remember: OFF"),
				false, true, bx, by, bh, &bx);
	} else if (m_section == 2) {
		// Solo & Hosting: tall world list, fields, buttons.
		m_layout.list = core::rect<s32>(cx, cy + (s32)(1.28f * u), cx + cw,
				cy + (s32)(6.52f * u));
		const f32 gy = cy + (f32)(6.96f * u);
		const f32 tight = cy + (f32)(6.68f * u);
		const f32 fh = 0.56f * u;
		const s32 avail = cw - gap;
		const f32 fr[2] = {0.62f, 0.38f};
		const Field fs[2] = {Field::Name, Field::Port};
		f32 fx = (f32)cx;
		for (int i = 0; i < 2; i++) {
			const s32 fw = (s32)(avail * fr[i]);
			m_layout.field_label[(int)fs[i]] = core::rect<s32>((s32)fx,
					(s32)tight, (s32)fx + fw, (s32)tight + (s32)(0.26f * u));
			m_layout.field_box[(int)fs[i]] = core::rect<s32>((s32)fx, (s32)gy,
					(s32)fx + fw, (s32)(gy + fh));
			fx += fw + gap;
		}
		const s32 by = cy + (s32)(7.64f * u);
		const s32 bh = (s32)(0.70f * u);
		m_layout.notice_y = by - (s32)(0.40f * u);
		s32 bx = cx;
		addButton("play", T("Play"), true, false, bx, by, bh, &bx);
		addButton("host", T(m_host ? "Host: ON" : "Host: OFF"), false, false,
				bx, by, bh, &bx);
		addButton("newworld", T("New world"), false, false, bx, by, bh, &bx);
		addButton("delete", T("Delete"), false, false, bx, by, bh, &bx);
	} else if (m_section == 3) {
		// Content & Mods: sub-tabs, list + details, action buttons.
		const s32 py = cy + (s32)(1.22f * u);
		const s32 ph = (s32)(0.46f * u);
		s32 bx = cx;
		addButton("sub_games", T("Games"), m_pkg_kind == 0, true, bx, py, ph, &bx);
		addButton("sub_mods", T("Mods"), m_pkg_kind == 1, true, bx, py, ph, &bx);
		addButton("sub_txps", T("Texture packs"), m_pkg_kind == 2, true, bx, py, ph, &bx);

		const s32 top = cy + (s32)(1.80f * u);
		const s32 bot = cy + (s32)(6.74f * u);
		const s32 left_w = (s32)((cw - gap) * 0.56f);
		m_layout.list = core::rect<s32>(cx, top, cx + left_w, bot);
		m_layout.details = core::rect<s32>(cx + left_w + gap, top, cx + cw, bot);

		const s32 by = cy + (s32)(6.88f * u);
		const s32 bh = (s32)(0.70f * u);
		m_layout.notice_y = by - (s32)(0.40f * u);
		bx = cx;
		const PkgEntry *sel = (m_sel_pkg >= 0 && m_sel_pkg < (int)m_pkgs.size()) ?
				&m_pkgs[m_sel_pkg] : nullptr;
		if (sel && m_pkg_kind == 2) {
			addButton("txp_toggle", T(sel->enabled ? "Disable" : "Enable"),
					!sel->enabled, false, bx, by, bh, &bx);
			if (sel->enabled && sel->order > 1)
				addButton("txp_up", T("Move up"), false, false, bx, by, bh, &bx);
			addButton("txp_down", T("Move down"), false, false, bx, by, bh, &bx);
		}
		addButton(sel ? "uninstall" : "uninstall_off", T("Uninstall"), false, false,
				bx, by, bh, &bx);
		addButton("contentdb", T("Browse ContentDB"), true, false, bx, by, bh, &bx);
	}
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
	m_card_dark = packTexture(driver, "lp_card_dark.png");
	m_field_tex = packTexture(driver, "lp_field.png");
	m_btn_ghost = packTexture(driver, "lp_btn_ghost.png");
	m_btn_ghost_hover = packTexture(driver, "lp_btn_ghost_hover.png");
	m_btn_ghost_pressed = packTexture(driver, "lp_btn_ghost_pressed.png");
	m_btn_primary = packTexture(driver, "lp_btn_primary.png");
	m_btn_primary_hover = packTexture(driver, "lp_btn_primary_hover.png");
	m_btn_primary_pressed = packTexture(driver, "lp_btn_primary_pressed.png");
}

void GUILuantiPlusMenu::refreshBackground(video::IVideoDriver *driver)
{
	const u64 now = porting::getTimeMs();
	LPShots &shots = LPShots::get();
	const int count = shots.count();
	if (count <= 0) {
		m_bg_tex = nullptr;
		return;
	}
	if (m_bg_first) {
		m_bg_first = false;
		int idx = -1;
		const std::string setting = g_settings->get("lp_bg_index");
		if (!setting.empty())
			idx = (int)std::strtol(setting.c_str(), nullptr, 10);
		if (idx < 0 || idx >= count) {
			u64 seed = now ^ (u64)(uintptr_t)this;
			seed = seed * 2654435761ull + 1ull;
			idx = (int)((seed >> 9) % (u64)count);
		}
		m_bg_index = idx;
		m_bg_last_switch_ms = now;
		g_settings->set("lp_bg_index", std::to_string(m_bg_index));
	}
	// LuaCraft: one change per menu change. A new image is prepared first
	// (downloaded when needed) so the fallback image never shows and is
	// replaced a moment later. Quick section switches only keep the last one.
	if (!m_bg_change_pending && now >= m_bg_last_switch_ms + 20000) {
		m_bg_change_pending = true;
		m_bg_candidate = -1;
		m_bg_request_ms = now;
		m_bg_last_switch_ms = now;
	}
	if (m_bg_change_pending && now >= m_bg_request_ms + 250) {
		if (m_bg_candidate < 0 || m_bg_candidate >= count) {
			int idx = m_bg_index;
			if (count > 1) {
				u64 seed = now ^ (now >> 7) ^ ((u64)(uintptr_t)this << 3);
				seed = seed * 6364136223846793005ull + 1442695040888963407ull;
				idx = (m_bg_index + 1 + (int)((seed >> 33) % (u64)(count - 1))) % count;
			}
			m_bg_candidate = idx;
		}
		const LPShots::PreloadResult res = shots.preload(driver, m_bg_candidate);
		if (res != LPShots::PreloadResult::Loading) {
			m_bg_index = m_bg_candidate;
			m_bg_candidate = -1;
			m_bg_change_pending = false;
			m_bg_last_switch_ms = now;
			// Keep Lua dialogs on the same image as the menu.
			g_settings->set("lp_bg_index", std::to_string(m_bg_index));
		}
	}
	int actual = m_bg_index;
	video::ITexture *tex = shots.getTexture(driver, m_bg_index, &actual);
	if (!tex)
		return;
	if (actual != m_bg_actual_index || tex != m_bg_tex) {
		if (m_bg_tex && m_bg_actual_index >= 0 && actual != m_bg_actual_index) {
			// Keep the previous image for a short crossfade.
			m_bg_prev_tex = m_bg_tex;
			m_bg_anim_ms = now;
		} else if (actual != m_bg_actual_index) {
			m_bg_prev_tex = nullptr;
		}
		m_bg_actual_index = actual;
		m_bg_tex = tex;
	}
}

// ---------------------------------------------------------------------------
// Data loading through the Lua bridge
// ---------------------------------------------------------------------------

std::string GUILuantiPlusMenu::savedLoginKey(const std::string &address, int port)
{
	std::string a = trimStr(address);
	for (char &c : a)
		c = (char)std::tolower((unsigned char)c);
	return a + ":" + std::to_string(port);
}

void GUILuantiPlusMenu::applySavedLogin(const std::string &address, int port,
		bool clear_if_missing)
{
	if (!m_remember_password) {
		if (clear_if_missing)
			m_field_values[(int)Field::Password].clear();
		return;
	}
	auto it = m_saved_logins.find(savedLoginKey(address, port));
	if (it == m_saved_logins.end() || it->second.accounts.empty()) {
		if (clear_if_missing)
			m_field_values[(int)Field::Password].clear();
		return;
	}
	SavedLoginServer &srv = it->second;
	srv.current = std::clamp(srv.current, 0, (int)srv.accounts.size() - 1);
	const SavedAccount &acc = srv.accounts[srv.current];
	if (!acc.name.empty())
		m_field_values[(int)Field::Name] = acc.name;
	m_field_values[(int)Field::Password] = acc.password;
}

void GUILuantiPlusMenu::rebuildServerView()
{
	m_server_view.clear();
	std::string q = trimStr(m_field_values[(int)Field::Search]);
	for (char &c : q)
		c = (char)std::tolower((unsigned char)c);
	for (size_t i = 0; i < m_servers.size(); i++) {
		if (q.empty()) {
			m_server_view.push_back((int)i);
			continue;
		}
		const ServerEntry &s = m_servers[i];
		std::string hay = s.name + " " + s.address + " " +
				std::to_string(s.port) + " " + s.description + " " +
				std::to_string(s.players);
		for (char &c : hay)
			c = (char)std::tolower((unsigned char)c);
		if (hay.find(q) != std::string::npos)
			m_server_view.push_back((int)i);
	}
}

void GUILuantiPlusMenu::scrollToRow(int row)
{
	if (m_layout.list.getHeight() <= 0)
		return;
	const f32 pad = 0.10f * m_layout.u;
	const f32 view_h = std::max(1.0f, (f32)m_layout.list.getHeight() - 2.0f * pad);
	const f32 top = (f32)row * m_row_h;
	if (top < m_scroll_px)
		m_scroll_px = top;
	else if (top + m_row_h > m_scroll_px + view_h)
		m_scroll_px = top + m_row_h - view_h;
	clampScroll(m_layout.screensize);
}

void GUILuantiPlusMenu::refreshOnline(bool syncFields)
{
	std::string out;
	Json::Value root;
	if (!callLua("online_list", "{}", &out) || !parseJson(out, root))
		return;

	std::string keep_addr, keep_port;
	// Saved logins are only present when the user accepted password saving.
	m_remember_password = jsonBool(root, "remember");
	// Remember the account shown for each server so the periodic refresh
	// does not reset the user's account choice.
	std::map<std::string, std::string> old_cur;
	for (const auto &kv : m_saved_logins) {
		const auto &srv = kv.second;
		if (srv.current >= 0 && srv.current < (int)srv.accounts.size())
			old_cur[kv.first] = srv.accounts[srv.current].name;
	}
	m_saved_logins.clear();
	if (root.isObject() && root["logins"].isObject()) {
		const Json::Value &logins = root["logins"];
		for (const std::string &key : logins.getMemberNames()) {
			const Json::Value &v = logins[key];
			if (!v.isObject())
				continue;
			SavedLoginServer srv;
			if (v["accounts"].isArray()) {
				for (const auto &a : v["accounts"]) {
					if (!a.isObject())
						continue;
					SavedAccount acc;
					acc.name = jsonStr(a, "name");
					acc.password = jsonStr(a, "password");
					srv.accounts.push_back(std::move(acc));
				}
			}
			if (srv.accounts.empty()) {
				SavedAccount acc;
				acc.name = jsonStr(v, "name");
				acc.password = jsonStr(v, "password");
				if (!acc.name.empty() || !acc.password.empty())
					srv.accounts.push_back(std::move(acc));
			}
			if (srv.accounts.empty())
				continue;
			// Last used account, unless the user selected another one.
			const std::string last = jsonStr(v, "name");
			for (size_t i = 0; i < srv.accounts.size(); i++) {
				if (srv.accounts[i].name == last) {
					srv.current = (int)i;
					break;
				}
			}
		auto old = old_cur.find(key);
			if (old != old_cur.end()) {
				for (size_t i = 0; i < srv.accounts.size(); i++) {
					if (srv.accounts[i].name == old->second) {
						srv.current = (int)i;
						break;
					}
				}
			}
			m_saved_logins[key] = std::move(srv);
		}
	}

	if (syncFields) {
		m_field_values[(int)Field::Name] = jsonStr(root, "name");
		m_field_values[(int)Field::Address] = jsonStr(root, "address");
		m_field_values[(int)Field::Port] = jsonStr(root, "port");
		if (m_field_values[(int)Field::Port].empty())
			m_field_values[(int)Field::Port] = "30000";
		const int sport = (int)std::strtol(
				m_field_values[(int)Field::Port].c_str(), nullptr, 10);
		applySavedLogin(m_field_values[(int)Field::Address],
				sport > 0 ? sport : 30000, true);
	} else if (m_sel_server >= 0 && m_sel_server < (int)m_servers.size()) {
		keep_addr = m_servers[m_sel_server].address;
		keep_port = std::to_string(m_servers[m_sel_server].port);
	}

	m_servers.clear();
	if (root.isObject() && root["servers"].isArray()) {
		for (const auto &s : root["servers"]) {
			ServerEntry e;
			e.name = jsonStr(s, "name");
			e.address = jsonStr(s, "address");
			e.description = jsonStr(s, "description");
			e.port = jsonInt(s, "port", 30000);
			e.players = jsonInt(s, "players");
			e.max_players = jsonInt(s, "max_players");
			e.ping = jsonInt(s, "ping", -1);
			e.favorite = jsonBool(s, "favorite");
			e.compatible = jsonBool(s, "compatible", true);
			if (!e.address.empty())
				m_servers.push_back(std::move(e));
		}
	}

	m_sel_server = -1;
	if (!keep_addr.empty()) {
		for (size_t i = 0; i < m_servers.size(); i++) {
			if (m_servers[i].address == keep_addr &&
					std::to_string(m_servers[i].port) == keep_port) {
				m_sel_server = (int)i;
				break;
			}
		}
	}
	if (m_sel_server < 0) {
		for (size_t i = 0; i < m_servers.size(); i++) {
			if (m_servers[i].address == m_field_values[(int)Field::Address] &&
					std::to_string(m_servers[i].port) ==
							m_field_values[(int)Field::Port]) {
				m_sel_server = (int)i;
				break;
			}
		}
	}
	if (m_sel_server < 0 && !m_servers.empty() && syncFields)
		m_sel_server = 0;
	rebuildServerView();
	clampScroll(m_layout.screensize);
}

void GUILuantiPlusMenu::refreshLocal(bool initial)
{
	std::string out;
	Json::Value root;
	if (!callLua("local_list", "{}", &out) || !parseJson(out, root))
		return;

	std::string keep_gameid, keep_name;
	if (m_sel_world >= 0 && m_sel_world < (int)m_worlds.size()) {
		keep_gameid = m_worlds[m_sel_world].gameid;
		keep_name = m_worlds[m_sel_world].name;
	}

	m_worlds.clear();
	m_games.clear();
	if (root.isObject() && root["games"].isArray()) {
		for (const auto &g : root["games"]) {
			GameEntry e;
			e.id = jsonStr(g, "id");
			e.title = jsonStr(g, "title", e.id);
			if (!e.id.empty())
				m_games.push_back(std::move(e));
		}
	}
	if (root.isObject() && root["worlds"].isArray()) {
		for (const auto &w : root["worlds"]) {
			WorldEntry e;
			e.index = jsonInt(w, "index");
			e.name = jsonStr(w, "name");
			e.game = jsonStr(w, "game");
			e.gameid = jsonStr(w, "gameid");
			if (e.index > 0)
				m_worlds.push_back(std::move(e));
		}
	}

	if (initial) {
		m_field_values[(int)Field::Name] = jsonStr(root, "name");
		m_field_values[(int)Field::Port] = jsonStr(root, "port");
		if (m_field_values[(int)Field::Port].empty())
			m_field_values[(int)Field::Port] = "30000";
		m_host = false;
	}

	m_sel_world = -1;
	if (!keep_name.empty()) {
		for (size_t i = 0; i < m_worlds.size(); i++) {
			if (m_worlds[i].name == keep_name && m_worlds[i].gameid == keep_gameid) {
				m_sel_world = (int)i;
				break;
			}
		}
	}
	if (m_sel_world < 0 && initial) {
		const int last = jsonInt(root, "last") - 1;
		if (last >= 0 && last < (int)m_worlds.size())
			m_sel_world = last;
	}
	if (m_sel_world < 0 && !m_worlds.empty())
		m_sel_world = 0;
	clampScroll(m_layout.screensize);
}

void GUILuantiPlusMenu::refreshContent()
{
	std::string old_path;
	if (m_sel_pkg >= 0 && m_sel_pkg < (int)m_pkgs.size())
		old_path = m_pkgs[m_sel_pkg].path;
	const int old_sel = m_sel_pkg;

	static const char *const kinds[] = {"games", "mods", "txps"};
	const int kind = std::clamp(m_pkg_kind, 0, 2);

	Json::Value arg;
	arg["kind"] = kinds[kind];
	std::string out;
	Json::Value root;
	if (!callLua("content_list", toJson(arg), &out) || !parseJson(out, root))
		return;

	m_pkgs.clear();
	if (root.isObject() && root["packages"].isArray()) {
		for (const auto &p : root["packages"]) {
			PkgEntry e;
			e.name = jsonStr(p, "name");
			e.title = jsonStr(p, "title", e.name);
			e.type = jsonStr(p, "type");
			e.path = jsonStr(p, "path");
			e.description = jsonStr(p, "description");
			e.author = jsonStr(p, "author");
			e.enabled = jsonBool(p, "enabled");
			e.order = jsonInt(p, "order");
			e.is_modpack = jsonBool(p, "is_modpack");
			if (!e.path.empty())
				m_pkgs.push_back(std::move(e));
		}
	}

	m_sel_pkg = -1;
	if (!old_path.empty()) {
		for (size_t i = 0; i < m_pkgs.size(); i++) {
			if (m_pkgs[i].path == old_path) {
				m_sel_pkg = (int)i;
				break;
			}
		}
	}
	if (m_sel_pkg < 0 && old_sel >= 0 && old_sel < (int)m_pkgs.size())
		m_sel_pkg = old_sel;
	if (m_sel_pkg < 0 && !m_pkgs.empty())
		m_sel_pkg = 0;
	clampScroll(m_layout.screensize);
}

void GUILuantiPlusMenu::refreshData(bool initial)
{
	switch (m_section) {
	case 1:
		refreshOnline(initial);
		break;
	case 2:
		refreshLocal(initial);
		break;
	case 3:
		refreshContent();
		break;
	default:
		break;
	}
}

void GUILuantiPlusMenu::pollAsync(u64 now)
{
	if (m_section != 1 || now < m_next_poll_ms)
		return;
	refreshOnline(false);
	computeLayout(m_layout.screensize);
	clampScroll(m_layout.screensize);
	if (!m_servers.empty() || (m_online_since_ms > 0 &&
			now - m_online_since_ms > 20000))
		m_online_pending = false;
	m_next_poll_ms = now + (m_online_pending ? 600 : 3000);
}

void GUILuantiPlusMenu::switchSection(int section)
{
	if (section < 0 || section >= (int)sections().size() || section == m_section)
		return;
#ifdef __ANDROID__
	if (m_edit_field != Field::None)
		m_jni_field_name.clear();
#endif
	m_edit_field = Field::None;
	m_confirm = Confirm::None;
	m_new_world = false;
	m_prev_section = m_section;
	m_section = section;
	const u64 now = porting::getTimeMs();
	m_content_anim_ms = now;
	m_title_anim_ms = now;
	m_title_anim_from_y = (m_prev_section >= 0 &&
			m_prev_section < (int)m_layout.titles.size()) ?
			(f32)m_layout.titles[m_prev_section].UpperLeftCorner.Y : 0.0f;
	m_bg_change_pending = true;
	m_bg_candidate = -1;
	m_bg_request_ms = now;
	m_scroll_px = 0.0f;
	m_notice.clear();
	m_drag_active = false;
	if (section == 1) {
		// Fetch the public server list as soon as the page opens; the C++
		// side polls until the async download has filled it.
		callLua("online_refresh", "{}");
		m_online_pending = true;
		m_online_since_ms = now;
		m_next_poll_ms = now + 600;
	}
	computeLayout(m_layout.screensize);
	refreshData(true);
	computeLayout(m_layout.screensize);
	clampScroll(m_layout.screensize);
}

void GUILuantiPlusMenu::closeNativeMenu()
{
	if (m_on_close)
		m_on_close();
	quitMenu();
}

void GUILuantiPlusMenu::onDialogClosed()
{
	// A classic Lua dialog (settings, ContentDB, package page) was closed:
	// refresh the data that may have changed and animate the content back in.
	refreshData(false);
	if (m_settings_open)
		refreshSettings();
	computeLayout(m_layout.screensize);
	clampScroll(m_layout.screensize);
	// No background change here: switchSection already requested one and the
	// debounce in refreshBackground prevents a double change.
	m_content_anim_ms = porting::getTimeMs();
}

void GUILuantiPlusMenu::setFieldValue(Field field, const std::string &value, bool commit)
{
	if (field <= Field::None || field >= Field::Count)
		return;
	std::string v = value;
	if (field == Field::Port) {
		std::string digits;
		for (char c : v) {
			if (std::isdigit((unsigned char)c) && digits.size() < 5)
				digits += c;
		}
		v = digits;
		if (commit && v.empty())
			v = "30000";
	} else if (commit) {
		v = trimStr(v);
	}
	m_field_values[(int)field] = v;
	if (field == Field::Search) {
		rebuildServerView();
		if (m_section == 1 && m_sel_server >= 0 &&
				std::find(m_server_view.begin(), m_server_view.end(),
						m_sel_server) == m_server_view.end())
			m_sel_server = -1;
		clampScroll(m_layout.screensize);
		return;
	}
	if (commit && (field == Field::Address || field == Field::Port) && m_lua) {
		Json::Value arg;
		arg["address"] = m_field_values[(int)Field::Address];
		arg["port"] = m_field_values[(int)Field::Port];
		callLua("online_select", toJson(arg));
		const int sport = (int)std::strtol(
				m_field_values[(int)Field::Port].c_str(), nullptr, 10);
		applySavedLogin(m_field_values[(int)Field::Address],
				sport > 0 ? sport : 30000, false);
		if (m_section == 1) {
			m_sel_server = -1;
			for (size_t i = 0; i < m_servers.size(); i++) {
				if (m_servers[i].address == m_field_values[(int)Field::Address] &&
						std::to_string(m_servers[i].port) ==
								m_field_values[(int)Field::Port]) {
					m_sel_server = (int)i;
					break;
				}
			}
		}
	}
}

void GUILuantiPlusMenu::startEdit(Field field)
{
	if (field <= Field::None || field >= Field::Count)
		return;
	m_edit_field = field;
	m_notice.clear();
#ifdef __ANDROID__
	if (!porting::hasPhysicalKeyboardAndroid()) {
		m_jni_field_name = "lp_field";
		porting::showTextInputDialog("", m_field_values[(int)field],
				field == Field::Password ? 3 : 2);
	} else {
		m_jni_field_name.clear();
	}
#endif
}

#ifdef __ANDROID__
void GUILuantiPlusMenu::getAndroidUIInput()
{
	const porting::AndroidDialogState state = getAndroidUIInputState();
	if (state == porting::DIALOG_SHOWN)
		return;
	if (m_set_edit_mode != 0) {
		m_jni_field_name.clear();
		if (state == porting::DIALOG_CANCELED ||
				porting::getLastInputDialogType() != porting::TEXT_INPUT) {
			m_set_edit_mode = 0;
			m_set_edit_idx = -1;
			m_set_edit_value.clear();
			return;
		}
		applySetEdit(porting::getInputDialogMessage());
		return;
	}
	if (m_edit_field == Field::None) {
		m_jni_field_name.clear();
		return;
	}
	Field field = m_edit_field;
	m_edit_field = Field::None;
	m_jni_field_name.clear();
	if (state == porting::DIALOG_CANCELED)
		return;
	if (porting::getLastInputDialogType() == porting::TEXT_INPUT) {
		setFieldValue(field, porting::getInputDialogMessage(), true);
		computeLayout(m_layout.screensize);
	}
}
#endif

void GUILuantiPlusMenu::selectRow(int row, u64 now)
{
	(void)now;
	if (row < 0)
		return;
	if (m_section == 1 && row < (int)m_server_view.size()) {
		m_sel_server = m_server_view[row];
		const ServerEntry &s = m_servers[m_sel_server];
		m_field_values[(int)Field::Address] = s.address;
		m_field_values[(int)Field::Port] = std::to_string(s.port);
		applySavedLogin(s.address, s.port, true);
		Json::Value arg;
		arg["address"] = s.address;
		arg["port"] = s.port;
		callLua("online_select", toJson(arg));
	} else if (m_section == 2 && row < (int)m_worlds.size()) {
		m_sel_world = row;
	} else if (m_section == 3 && row < (int)m_pkgs.size()) {
		m_sel_pkg = row;
	} else {
		return;
	}
	computeLayout(m_layout.screensize);
}

void GUILuantiPlusMenu::handleAction(const std::string &id, u64 now)
{
	if (id == "ov_cancel") {
		m_confirm = Confirm::None;
		m_new_world = false;
		m_edit_field = Field::None;
		computeLayout(m_layout.screensize);
		return;
	}
	if (id == "ov_game_prev" || id == "ov_game_next") {
		if (!m_games.empty()) {
			const int n = (int)m_games.size();
			m_new_game_idx += (id == "ov_game_next") ? 1 : -1;
			m_new_game_idx = ((m_new_game_idx % n) + n) % n;
		}
		computeLayout(m_layout.screensize);
		return;
	}
	if (id == "ov_create") {
		const std::string name = trimStr(m_field_values[(int)Field::NewWorldName]);
		if (name.empty()) {
			showNotice(T("Enter a world name."));
			return;
		}
		if (m_games.empty() || m_new_game_idx < 0 ||
				m_new_game_idx >= (int)m_games.size()) {
			showNotice(T("No game is installed."));
			return;
		}
		Json::Value arg;
		arg["name"] = name;
		arg["gameid"] = m_games[m_new_game_idx].id;
		std::string out;
		Json::Value res;
		callLua("local_create", toJson(arg), &out);
		const std::string err = parseJson(out, res) ? jsonStr(res, "error") : "";
		if (!err.empty()) {
			showNotice(T("Could not create the world: ") + err);
			return;
		}
		m_new_world = false;
		m_edit_field = Field::None;
		refreshLocal(false);
		for (size_t i = 0; i < m_worlds.size(); i++) {
			if (m_worlds[i].name == name) {
				m_sel_world = (int)i;
				break;
			}
		}
		showNotice(T("World created."));
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	}
	if (id == "ov_confirm") {
		if (m_confirm == Confirm::DeleteWorld) {
			if (m_sel_world >= 0 && m_sel_world < (int)m_worlds.size()) {
				Json::Value arg;
				arg["index"] = m_worlds[m_sel_world].index;
				std::string out;
				Json::Value res;
				callLua("local_delete", toJson(arg), &out);
				const std::string err = parseJson(out, res) ?
						jsonStr(res, "error") : "";
				showNotice(err.empty() ? T("World deleted.") : err);
				m_confirm = Confirm::None;
				refreshLocal(false);
			}
		} else if (m_confirm == Confirm::UninstallPkg) {
			if (m_sel_pkg >= 0 && m_sel_pkg < (int)m_pkgs.size()) {
				Json::Value arg;
				arg["path"] = m_pkgs[m_sel_pkg].path;
				arg["type"] = m_pkgs[m_sel_pkg].type;
				std::string out;
				Json::Value res;
				callLua("content_uninstall", toJson(arg), &out);
				const std::string err = parseJson(out, res) ?
						jsonStr(res, "error") : "";
				showNotice(err.empty() ? T("Package removed.") : err);
				m_confirm = Confirm::None;
				refreshContent();
			}
		}
		m_confirm = Confirm::None;
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	}

	if (m_confirm != Confirm::None || m_new_world)
		return;

	if (id == "classic") {
		closeNativeMenu();
		return;
	}
	if (id == "settings") {
		openSettings();
		return;
	}

	// Multiplayer
	if (id == "account") {
		const std::string addr = trimStr(m_field_values[(int)Field::Address]);
		int port = (int)std::strtol(
				m_field_values[(int)Field::Port].c_str(), nullptr, 10);
		if (port <= 0)
			port = 30000;
		auto it = m_saved_logins.find(savedLoginKey(addr, port));
		if (it != m_saved_logins.end() && it->second.accounts.size() > 1) {
			const int n = (int)it->second.accounts.size();
			it->second.current = (it->second.current + 1) % n;
			applySavedLogin(addr, port, false);
			const std::string &an = it->second.accounts[it->second.current].name;
			showNotice(T("Account") + " " + std::to_string(it->second.current + 1) +
					"/" + std::to_string(n) + (an.empty() ? "" : " - " + an));
			computeLayout(m_layout.screensize);
			clampScroll(m_layout.screensize);
		}
		return;
	} else if (id == "update") {
#ifdef __ANDROID__
		if (m_update_state == "available") {
			porting::updateDownload();
			showNotice(T("Downloading update..."));
			m_update_next_poll_ms = now;
		} else if (m_update_state == "ready" ||
				m_update_state == "permission") {
			porting::updateInstall();
			m_update_next_poll_ms = now;
		} else if (m_update_state != "checking" &&
				m_update_state != "downloading") {
			m_update_started = false;
			pollUpdate(now);
			showNotice(T("Checking for updates..."));
		}
#else
		showNotice(T("Update check is only available on Android."));
#endif
		return;
	} else if (id == "join") {
		const std::string addr = trimStr(m_field_values[(int)Field::Address]);
		const int port = (int)std::strtol(
				m_field_values[(int)Field::Port].c_str(), nullptr, 10);
		if (addr.empty() || port < 1 || port > 65535) {
			showNotice(T("Enter a valid address and port."));
			return;
		}
		Json::Value arg;
		arg["address"] = addr;
		arg["port"] = port;
		arg["name"] = trimStr(m_field_values[(int)Field::Name]);
		arg["password"] = m_field_values[(int)Field::Password];
		std::string out;
		Json::Value res;
		callLua("online_join", toJson(arg), &out);
		const std::string err = parseJson(out, res) ? jsonStr(res, "error") : "";
		if (!err.empty())
			showNotice(T("Could not join: ") + err);
		return;
	} else if (id == "favorite") {
		if (m_sel_server < 0 || m_sel_server >= (int)m_servers.size()) {
			showNotice(T("Select a server or enter its address first."));
			return;
		}
		ServerEntry s = m_servers[m_sel_server];
		Json::Value arg;
		arg["address"] = s.address;
		arg["port"] = s.port;
		arg["favorite"] = !s.favorite;
		callLua("online_favorite", toJson(arg));
		showNotice(T(s.favorite ? "Removed from favorites." : "Added to favorites."));
		refreshOnline(false);
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	} else if (id == "remember") {
		Json::Value arg;
		arg["value"] = !m_remember_password;
		std::string out;
		Json::Value res;
		callLua("online_remember", toJson(arg), &out);
		const bool on = parseJson(out, res) ? jsonBool(res, "remember") :
				!m_remember_password;
		m_remember_password = on;
		refreshOnline(false);
		const int sport = (int)std::strtol(
				m_field_values[(int)Field::Port].c_str(), nullptr, 10);
		applySavedLogin(m_field_values[(int)Field::Address],
				sport > 0 ? sport : 30000, !on);
		showNotice(T(on ? "Passwords will be saved on this device." :
				"Passwords will not be saved."));
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	} else if (id == "refresh") {
		callLua("online_refresh", "{}");
		m_online_pending = true;
		m_online_since_ms = now;
		m_next_poll_ms = now + 600;
		showNotice(T("Refreshing server list..."));
		refreshOnline(false);
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	}

	// Solo & Hosting
	if (id == "play") {
		if (m_sel_world < 0 || m_sel_world >= (int)m_worlds.size()) {
			showNotice(T("Create or select a world first."));
			return;
		}
		const int port = (int)std::strtol(
				m_field_values[(int)Field::Port].c_str(), nullptr, 10);
		if (port < 1 || port > 65535) {
			showNotice(T("Enter a valid port."));
			return;
		}
		Json::Value arg;
		arg["index"] = m_worlds[m_sel_world].index;
		arg["name"] = trimStr(m_field_values[(int)Field::Name]);
		arg["port"] = std::to_string(port);
		arg["host"] = m_host;
		std::string out;
		Json::Value res;
		callLua("local_play", toJson(arg), &out);
		const std::string err = parseJson(out, res) ? jsonStr(res, "error") : "";
		if (!err.empty())
			showNotice(T("Could not start: ") + err);
		return;
	} else if (id == "host") {
		m_host = !m_host;
		computeLayout(m_layout.screensize);
		return;
	} else if (id == "newworld") {
		m_new_world = true;
		m_confirm = Confirm::None;
		m_field_values[(int)Field::NewWorldName].clear();
		m_new_game_idx = 0;
		if (m_sel_world >= 0 && m_sel_world < (int)m_worlds.size()) {
			for (size_t i = 0; i < m_games.size(); i++) {
				if (m_games[i].id == m_worlds[m_sel_world].gameid) {
					m_new_game_idx = (int)i;
					break;
				}
			}
		}
		computeLayout(m_layout.screensize);
		startEdit(Field::NewWorldName);
		return;
	} else if (id == "delete") {
		if (m_sel_world < 0 || m_sel_world >= (int)m_worlds.size()) {
			showNotice(T("Select a world first."));
			return;
		}
		m_confirm = Confirm::DeleteWorld;
		computeLayout(m_layout.screensize);
		return;
	}

	// Content & Mods
	if (id == "sub_games" || id == "sub_mods" || id == "sub_txps") {
		m_pkg_kind = (id == "sub_games") ? 0 : (id == "sub_mods") ? 1 : 2;
		m_sel_pkg = -1;
		m_scroll_px = 0.0f;
		refreshContent();
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	} else if (id == "txp_toggle") {
		if (m_sel_pkg < 0 || m_sel_pkg >= (int)m_pkgs.size())
			return;
		Json::Value arg;
		arg["path"] = m_pkgs[m_sel_pkg].path;
		arg["enable"] = !m_pkgs[m_sel_pkg].enabled;
		callLua("content_toggle", toJson(arg));
		refreshContent();
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	} else if (id == "txp_up" || id == "txp_down") {
		if (m_sel_pkg < 0 || m_sel_pkg >= (int)m_pkgs.size())
			return;
		Json::Value arg;
		arg["path"] = m_pkgs[m_sel_pkg].path;
		arg["delta"] = (id == "txp_up") ? -1 : 1;
		callLua("content_move", toJson(arg));
		refreshContent();
		computeLayout(m_layout.screensize);
		clampScroll(m_layout.screensize);
		return;
	} else if (id == "uninstall") {
		if (m_sel_pkg < 0 || m_sel_pkg >= (int)m_pkgs.size()) {
			showNotice(T("Select a package first."));
			return;
		}
		m_confirm = Confirm::UninstallPkg;
		computeLayout(m_layout.screensize);
		return;
	} else if (id == "contentdb") {
		// Keep the native menu behind the ContentDB dialog.
		Json::Value arg;
		arg["tab"] = "content";
		arg["dialog"] = "btn_contentdb";
		callLua("open_classic", toJson(arg));
		return;
	}
}

s32 GUILuantiPlusMenu::listRowAt(s32 x, s32 y) const
{
	const Layout &L = m_layout;
	if (L.list.getWidth() <= 0 || L.list.getHeight() <= 0)
		return -1;
	const s32 pad = (s32)(0.10f * L.u);
	core::rect<s32> inner = L.list;
	inner.UpperLeftCorner.X += pad;
	inner.UpperLeftCorner.Y += pad;
	inner.LowerRightCorner.X -= pad;
	inner.LowerRightCorner.Y -= pad;
	if (!inner.isPointInside(core::position2d<s32>(x, y)))
		return -1;
	const f32 rel = (f32)(y - inner.UpperLeftCorner.Y) + m_scroll_px;
	const int row = (int)(rel / m_row_h);
	if (row < 0 || row >= rowCount())
		return -1;
	return row;
}

bool GUILuantiPlusMenu::OnEvent(const SEvent &event)
{
	const u64 now = porting::getTimeMs();

	if (event.EventType == EET_GAMEPAD_BUTTON_EVENT &&
			event.GamepadButtonEvent.PressedDown) {
		if (handleGamepad(event, now))
			return true;
	}

	if (m_settings_open && event.EventType == EET_KEY_INPUT_EVENT) {
		handleSettingsKey(event);
		return true;
	}

	if (event.EventType == EET_KEY_INPUT_EVENT && m_edit_field != Field::None) {
		if (!event.KeyInput.PressedDown)
			return true;
		const EKEY_CODE key = event.KeyInput.Key;
		if (key == KEY_ESCAPE) {
			m_edit_field = Field::None;
			return true;
		}
		if (key == KEY_RETURN) {
			Field f = m_edit_field;
			m_edit_field = Field::None;
			setFieldValue(f, m_field_values[(int)f], true);
			computeLayout(m_layout.screensize);
			return true;
		}
		if (key == KEY_BACK) {
			std::string &v = m_field_values[(int)m_edit_field];
			if (!v.empty()) {
				size_t p = v.size() - 1;
				while (p > 0 && ((unsigned char)v[p] & 0xC0) == 0x80)
					p--;
				v.erase(p);
			}
			return true;
		}
		const wchar_t ch = event.KeyInput.Char;
		if (ch >= 32 && ch != 127) {
			std::string &v = m_field_values[(int)m_edit_field];
			if (v.size() < 160)
				setFieldValue(m_edit_field,
						v + wide_to_utf8(std::wstring(1, ch)), false);
			return true;
		}
		return true;
	}

	if (event.EventType == EET_MOUSE_INPUT_EVENT) {
		const s32 x = event.MouseInput.X;
		const s32 y = event.MouseInput.Y;
		const core::position2d<s32> pos(x, y);

		if (m_settings_open) {
			m_pointer = pos;
			if (event.MouseInput.Event == EMIE_LMOUSE_PRESSED_DOWN)
				return handleSettingsPress(pos, now);
			if (event.MouseInput.Event == EMIE_MOUSE_MOVED) {
				if (m_set_drag) {
					const s32 dy = m_set_drag_start_y - y;
					if (std::abs(dy) > std::max<s32>(6,
							(s32)(0.10f * m_layout.u)))
						m_set_drag_moved = true;
					if (m_set_drag_moved) {
						if (m_set_drag == 1)
							m_set_left_scroll = std::clamp(
									m_set_drag_start_scroll + (f32)dy,
									0.0f, m_set_left_max);
						else
							m_set_right_scroll = std::clamp(
									m_set_drag_start_scroll + (f32)dy,
									0.0f, m_set_right_max);
					}
				}
				return true;
			}
			if (event.MouseInput.Event == EMIE_LMOUSE_LEFT_UP) {
				m_set_drag = 0;
				return true;
			}
			if (event.MouseInput.Event == EMIE_MOUSE_WHEEL) {
				m_set_right_scroll = std::clamp(m_set_right_scroll -
						event.MouseInput.Wheel * (f32)(0.8f * m_layout.u),
						0.0f, m_set_right_max);
				return true;
			}
			if (event.MouseInput.Event == EMIE_LMOUSE_PRESSED_DOWN) {
				return handleSettingsPress(pos, now);
			}
			return true;
		}

		if (event.MouseInput.Event == EMIE_LMOUSE_PRESSED_DOWN) {
			m_pointer = pos;
			if (m_confirm != Confirm::None || m_new_world) {
				for (const auto &b : m_layout.buttons) {
					if (b.rect.isPointInside(pos)) {
						handleAction(b.id, now);
						return true;
					}
				}
				if (m_new_world) {
					const core::rect<s32> &fb =
							m_layout.field_box[(int)Field::NewWorldName];
					if (fb.getWidth() > 0 && fb.isPointInside(pos))
						startEdit(Field::NewWorldName);
				}
				return true;
			}
			if (m_layout.settings.isPointInside(pos)) {
				openSettings();
				return true;
			}
			const auto &defs = sections();
			for (size_t i = 0; i < m_layout.titles.size() && i < defs.size(); i++) {
				if (m_layout.titles[i].isPointInside(pos)) {
					switchSection((int)i);
					return true;
				}
			}
			if ((m_section == 0 || m_section == 4) &&
					m_layout.classic.isPointInside(pos)) {
				closeNativeMenu();
				return true;
			}
			for (const auto &b : m_layout.buttons) {
				if (b.rect.isPointInside(pos)) {
					handleAction(b.id, now);
					return true;
				}
			}
			for (int f = 1; f < (int)Field::Count; f++) {
				const core::rect<s32> &r = m_layout.field_box[f];
				if (r.getWidth() > 0 && r.isPointInside(pos)) {
					startEdit((Field)f);
					return true;
				}
			}
			if (m_section >= 1 && m_section <= 3 &&
					m_layout.list.isPointInside(pos) && rowCount() > 0) {
				m_drag_active = true;
				m_drag_moved = false;
				m_drag_start_x = x;
				m_drag_start_y = y;
				m_drag_last_y = y;
				m_drag_start_scroll = m_scroll_px;
				return true;
			}
			if (m_edit_field != Field::None)
				m_edit_field = Field::None;
			return true;
		}

		if (event.MouseInput.Event == EMIE_MOUSE_MOVED) {
			m_pointer = pos;
			if (m_drag_active) {
				const s32 thresh = std::max<s32>(10, (s32)(0.14f * m_layout.u));
				if (std::abs(y - m_drag_start_y) > thresh)
					m_drag_moved = true;
				if (m_drag_moved) {
					m_scroll_px = m_drag_start_scroll +
							(f32)(m_drag_start_y - y);
					clampScroll(m_layout.screensize);
				}
				return true;
			}
			return false;
		}

		if (event.MouseInput.Event == EMIE_LMOUSE_LEFT_UP) {
			m_pointer = pos;
			if (m_drag_active) {
				m_drag_active = false;
				if (!m_drag_moved) {
					const int row = listRowAt(x, y);
					if (row >= 0)
						selectRow(row, now);
				}
				return true;
			}
			if (m_confirm != Confirm::None || m_new_world)
				return true;
			return Parent ? Parent->OnEvent(event) : false;
		}

		if (event.MouseInput.Event == EMIE_MOUSE_WHEEL) {
			if (m_confirm == Confirm::None && !m_new_world &&
					m_section >= 1 && m_section <= 3 && rowCount() > 0) {
				m_scroll_px -= event.MouseInput.Wheel * m_row_h;
				clampScroll(m_layout.screensize);
				return true;
			}
		}
	}

	return Parent ? Parent->OnEvent(event) : false;
}

// ---------------------------------------------------------------------------
// Drawing
// ---------------------------------------------------------------------------

void GUILuantiPlusMenu::drawBackground(video::IVideoDriver *driver, u64 now)
{
	const v2u32 size = m_layout.screensize;
	const s32 W = (s32)size.X, H = (s32)size.Y;
	refreshBackground(driver);
	auto drawCover = [&](video::ITexture *tex, int alpha) {
		if (!tex)
			return;
		const core::dimension2d<u32> dim = tex->getOriginalSize();
		if (dim.Width <= 0 || dim.Height <= 0)
			return;
		const f32 scale = std::max((f32)W / (f32)dim.Width,
				(f32)H / (f32)dim.Height);
		const f32 sw = (f32)W / scale, sh = (f32)H / scale;
		const f32 sx0 = ((f32)dim.Width - sw) * 0.5f;
		const f32 sy0 = ((f32)dim.Height - sh) * 0.5f;
		core::rect<s32> src((s32)sx0, (s32)sy0,
				(s32)(sx0 + sw), (s32)(sy0 + sh));
		video::SColor color(alpha, 255, 255, 255);
		draw2DImageFilterScaled(driver, tex,
				core::rect<s32>(0, 0, W, H), src, nullptr,
				alpha < 255 ? &color : nullptr, alpha < 255);
	};
	drawCover(m_bg_tex, 255);
	if (m_bg_prev_tex && m_bg_prev_tex != m_bg_tex) {
		const u64 dur = 420;
		const u64 elapsed = (now >= m_bg_anim_ms) ? (now - m_bg_anim_ms) : 0;
		if (elapsed < dur) {
			const f32 t = (f32)elapsed / (f32)dur;
			const int a = (int)std::round(255.0f * (1.0f - t));
			drawCover(m_bg_prev_tex, std::clamp(a, 0, 255));
		} else {
			m_bg_prev_tex = nullptr;
		}
	}
	// Dark veil so white text stays readable on every screenshot.
	driver->draw2DRectangle(video::SColor(62, 5, 5, 5),
			core::rect<s32>(0, 0, W, H));
	// Left column gradient behind the section titles.
	const s32 left_w = (s32)(4.55f * m_layout.u);
	const int bands = 8;
	for (int i = 0; i < bands; i++) {
		const s32 x0 = left_w * i / bands;
		const s32 x1 = left_w * (i + 1) / bands;
		const s32 a = (s32)(145.0f * (1.0f - (f32)i / (f32)bands));
		driver->draw2DRectangle(video::SColor(a, 5, 5, 5),
				core::rect<s32>(x0, 0, x1, H));
	}
	// Bottom gradient behind the footer credits.
	const s32 bar_h = std::max<s32>((s32)(0.95f * m_layout.u), 36);
	const int rows = 5;
	for (int i = 0; i < rows; i++) {
		const s32 y0 = H - bar_h + bar_h * i / rows;
		const s32 y1 = H - bar_h + bar_h * (i + 1) / rows;
		const s32 a = (s32)(150.0f * ((f32)i / (f32)rows));
		driver->draw2DRectangle(video::SColor(a, 5, 5, 5),
				core::rect<s32>(0, y0, W, y1));
	}
}

void GUILuantiPlusMenu::drawChrome(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	const f32 u = L.u;
	const auto &defs = sections();

	// Brand block (logo + name).
	const s32 logo_sz = (s32)(1.02f * u);
	const s32 lx = L.ox + (s32)(0.34f * u);
	const s32 ly = L.oy + (s32)(0.42f * u);
	if (m_logo_tex) {
		const core::dimension2d<u32> ld = m_logo_tex->getOriginalSize();
		driver->draw2DImage(m_logo_tex,
				core::rect<s32>(lx, ly, lx + logo_sz, ly + logo_sz),
				core::rect<s32>(0, 0, (s32)ld.Width, (s32)ld.Height),
				nullptr, nullptr, true);
	}
	const s32 bx = lx + logo_sz + (s32)(0.22f * u);
	drawString(driver, nullptr, "LuaCraft", bx, ly + (s32)(0.02f * u),
			fontPx(u, 1.02f), true, COL_TITLE);
	drawString(driver, nullptr, "ANDROID CLIENT", bx, ly + (s32)(0.62f * u),
			fontPx(u, 0.46f), true, COL_MUTED);

	// Thin separator above the section list.
	const s32 sep_y = L.oy + (s32)(1.74f * u);
	driver->draw2DRectangle(COL_LINE, core::rect<s32>(
			L.ox + (s32)(0.34f * u), sep_y,
			L.ox + (s32)(4.14f * u), sep_y + 1));

	// Section titles on the left.
	for (size_t i = 0; i < defs.size() && i < L.titles.size(); i++) {
		const bool active = ((int)i == m_section);
		const core::rect<s32> &r = L.titles[i];
		if (active) {
			const s32 bar_w = std::max<s32>(3, (s32)(0.055f * u));
			// Slide the white indicator from the previous section title.
			f32 target_y = (f32)r.UpperLeftCorner.Y;
			const u64 dur = 240;
			const u64 elapsed = (now >= m_title_anim_ms) ? (now - m_title_anim_ms) : dur;
			f32 y = target_y;
			if (elapsed < dur) {
				const f32 t = (f32)elapsed / (f32)dur;
				const f32 e = 1.0f - (1.0f - t) * (1.0f - t) * (1.0f - t);
				y = m_title_anim_from_y + (target_y - m_title_anim_from_y) * e;
			}
			const s32 y0 = (s32)y + (s32)(0.08f * u);
			const s32 y1 = (s32)y + r.getHeight() - (s32)(0.10f * u);
			const f32 fadv = 0.5f - 0.5f * std::cos(3.14159265f *
					std::min<f32>(1.0f, (f32)elapsed / (f32)dur));
			driver->draw2DRectangle(video::SColor((u32)(255.0f * fadv), 255, 255, 255),
					core::rect<s32>(r.UpperLeftCorner.X, y0,
							r.UpperLeftCorner.X + bar_w, y1));
		}
		drawString(driver, &L.titles[i], defs[i].title,
				r.UpperLeftCorner.X + (s32)(0.22f * u),
				r.UpperLeftCorner.Y + (s32)(0.06f * u),
				fontPx(u, 1.28f), true,
				active ? COL_TITLE : COL_INACTIVE);
	}

	// Settings (ghost) button, bottom left.
	{
		const core::rect<s32> &r = L.settings;
		drawNine(driver, m_btn_ghost, r, 12, nullptr, u);
		drawStringCentered(driver, nullptr, T("Settings"), r,
				fontPx(u, 0.78f), true, COL_BTN_TEXT);
		drawString(driver, nullptr, "Native menu - LuaCraft 1.0.0",
				L.ox + (s32)(0.44f * u), L.oy + (s32)(9.62f * u),
				fontPx(u, 0.52f), false, COL_FAINT);
	}

	// Footer credits.
	const s32 fpx = fontPx(u, 0.56f);
	const s32 fy = (s32)L.screensize.Y - (s32)(0.42f * u);
	const std::string credit = std::string("Background: ") +
			LPShots::get().creditLine(m_bg_actual_index);
	core::rect<s32> left_clip((s32)(0.40f * u), fy,
			(s32)L.screensize.X - (s32)(3.4f * u), fy + (s32)(0.4f * u));
	drawString(driver, &left_clip, credit, (s32)(0.40f * u), fy, fpx, false,
			COL_FAINT);
	drawStringRight(driver, nullptr, "Screenshots CC BY-SA - Wikimedia Commons",
			(s32)L.screensize.X - (s32)(0.40f * u), fy, fpx, false, COL_FAINT);
}

void GUILuantiPlusMenu::drawField(video::IVideoDriver *driver, Field field,
		const std::string &label, const std::string &placeholder, bool password)
{
	const Layout &L = m_layout;
	const s32 idx = (int)field;
	const core::rect<s32> &r = L.field_box[idx];
	if (r.getWidth() <= 0 || r.getHeight() <= 0)
		return;
	const core::rect<s32> &lr = L.field_label[idx];
	drawString(driver, nullptr, label, lr.UpperLeftCorner.X,
			lr.UpperLeftCorner.Y, fontPx(L.u, 0.64f), true, COL_MUTED);

	const bool editing = (m_edit_field == field);
	drawNine(driver, m_field_tex, r, 14, nullptr, L.u);
	if (editing) {
		driver->draw2DRectangle(video::SColor(255, 255, 255, 255),
				core::rect<s32>(r.UpperLeftCorner.X + (s32)(0.16f * L.u),
						r.LowerRightCorner.Y - (s32)(0.055f * L.u),
						r.LowerRightCorner.X - (s32)(0.16f * L.u),
						r.LowerRightCorner.Y - (s32)(0.025f * L.u)));
	}

	const std::string &val = m_field_values[idx];
	std::string shown = val;
	if (password)
		shown = std::string(val.size(), '*');
	const bool empty = shown.empty();
	if (empty)
		shown = placeholder;
	if (editing)
		shown += "|";
	const s32 tx = r.UpperLeftCorner.X + (s32)(0.18f * L.u);
	const unsigned int px = fontPx(L.u, 0.86f);
	const unsigned int th = textHeight("Ag", px, false);
	const s32 ty = r.UpperLeftCorner.Y +
			(r.getHeight() - (s32)th) / 2 - (s32)(0.02f * L.u);
	core::rect<s32> clip = r;
	clip.UpperLeftCorner.X += (s32)(0.10f * L.u);
	clip.LowerRightCorner.X -= (s32)(0.10f * L.u);
	// Right-align the end of the text when it is too long.
	gui::IGUIFont *font = getFontPx(px, false);
	s32 sx = tx;
	if (font) {
		const s32 tw = (s32)font->getDimension(utf8_to_wide(shown).c_str()).Width;
		const s32 avail = clip.getWidth();
		if (tw > avail)
			sx = tx - (tw - avail);
	}
	drawString(driver, &clip, shown, sx, ty, px, false,
			empty && !editing ? COL_FAINT : COL_TITLE, false);
}

void GUILuantiPlusMenu::drawServerList(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	const f32 u = L.u;
	drawNine(driver, m_card_tex, L.list, 20, nullptr, u);
	const s32 pad = (s32)(0.10f * u);
	core::rect<s32> inner = L.list;
	inner.UpperLeftCorner.X += pad;
	inner.UpperLeftCorner.Y += pad;
	inner.LowerRightCorner.X -= pad;
	inner.LowerRightCorner.Y -= pad;

	if (m_servers.empty() || m_server_view.empty()) {
		const std::string msg = m_servers.empty() ?
				(m_online_pending ? T("Loading servers...") :
				T("No servers loaded. Tap Refresh to fetch the public list.")) :
				T("No server matches your search.");
		auto lines = wrapText(msg, fontPx(u, 0.84f), false, inner.getWidth() -
				(s32)(0.8f * u));
		s32 y = inner.UpperLeftCorner.Y +
				(inner.getHeight() - (s32)lines.size() * (s32)(0.46f * u)) / 2;
		for (const auto &ln : lines) {
			drawStringCentered(driver, &inner, ln,
					core::rect<s32>(inner.UpperLeftCorner.X, y,
							inner.LowerRightCorner.X,
							y + (s32)(0.46f * u)),
					fontPx(u, 0.84f), false, COL_MUTED);
			y += (s32)(0.46f * u);
		}
		return;
	}

	const s32 row_h = (s32)m_row_h;
	const int total = (int)m_server_view.size();
	const int first = std::max(0, (int)(m_scroll_px / (f32)row_h));
	const f32 frac = m_scroll_px - (f32)first * (f32)row_h;
	s32 y = inner.UpperLeftCorner.Y - (s32)frac;
	for (int i = first; i < total && y < inner.LowerRightCorner.Y; i++, y += row_h) {
		const ServerEntry &s = m_servers[m_server_view[i]];
		const s32 row_top = std::max(y + 2, inner.UpperLeftCorner.Y);
		const s32 row_bot = std::min(y + row_h - 3, inner.LowerRightCorner.Y);
		if (row_bot <= row_top)
			continue;
		const bool sel = (m_server_view[i] == m_sel_server);
		const core::rect<s32> rr(inner.UpperLeftCorner.X, row_top,
				inner.LowerRightCorner.X, row_bot);
		if (sel) {
			driver->draw2DRectangle(COL_ROW_SEL, rr);
			driver->draw2DRectangle(COL_TITLE, core::rect<s32>(
					rr.UpperLeftCorner.X, rr.UpperLeftCorner.Y,
					rr.UpperLeftCorner.X + std::max<s32>(3, (s32)(0.06f * u)),
					rr.LowerRightCorner.Y));
		} else if (i > first && y - 1 >= inner.UpperLeftCorner.Y) {
			driver->draw2DRectangle(COL_ROW_LINE, core::rect<s32>(
					rr.UpperLeftCorner.X + (s32)(0.14f * u), y - 1,
					rr.LowerRightCorner.X - (s32)(0.14f * u), y));
		}
		const s32 clip_top = std::max(y, inner.UpperLeftCorner.Y);
		const s32 clip_bot = std::min(y + row_h, inner.LowerRightCorner.Y);
		if (clip_bot <= clip_top)
			continue;
		const s32 tx = inner.UpperLeftCorner.X + (s32)(0.22f * u);
		const s32 badge_w = (s32)(1.9f * u);
		const s32 title_w = inner.getWidth() - (s32)(0.30f * u) - badge_w;
		core::rect<s32> tclip(tx, clip_top, tx + std::max<s32>(40, title_w),
				clip_bot);
		drawString(driver, &tclip, s.name, tx, y + (s32)(0.07f * u),
				fontPx(u, 0.86f), true, sel ? COL_TITLE : COL_BODY);
		std::string sub = s.address + ":" + std::to_string(s.port);
		if (!s.compatible)
			sub += "   (older server)";
		drawString(driver, &tclip, sub, tx, y + (s32)(0.42f * u),
				fontPx(u, 0.64f), false, sel ? COL_BODY : COL_MUTED);
		const s32 rx = inner.LowerRightCorner.X - (s32)(0.18f * u);
		if (s.max_players > 0 || s.players > 0) {
			const std::string pl = std::to_string(s.players) + "/" +
					std::to_string(s.max_players);
			core::rect<s32> bclip(inner.UpperLeftCorner.X + inner.getWidth() -
					badge_w, clip_top, inner.LowerRightCorner.X, clip_bot);
			drawStringRight(driver, &bclip, pl, rx, y + (s32)(0.09f * u),
					fontPx(u, 0.64f), true, sel ? COL_TITLE : COL_BODY);
		}
		if (s.favorite) {
			core::rect<s32> bclip(inner.UpperLeftCorner.X + inner.getWidth() -
					badge_w, clip_top, inner.LowerRightCorner.X, clip_bot);
			drawStringRight(driver, &bclip, "FAVORITE", rx,
					y + (s32)(0.44f * u), fontPx(u, 0.52f), true, COL_MUTED);
		}
	}

	// Scroll indicator.
	const f32 total_h = (f32)total * (f32)row_h;
	const f32 vis_h = (f32)inner.getHeight();
	if (total_h > vis_h) {
		const s32 tx1 = inner.LowerRightCorner.X - std::max<s32>(4, (s32)(0.06f * u));
		const s32 tx0 = tx1 - std::max<s32>(3, (s32)(0.05f * u));
		driver->draw2DRectangle(video::SColor(40, 255, 255, 255),
				core::rect<s32>(tx0, inner.UpperLeftCorner.Y, tx1,
						inner.LowerRightCorner.Y));
		const f32 thumb_h = std::max((f32)inner.getHeight() * vis_h / total_h,
				(f32)(0.5f * u));
		const f32 max_scroll = std::max(1.0f, total_h - vis_h);
		const f32 tpos = inner.UpperLeftCorner.Y +
				(f32)(inner.getHeight() - (s32)thumb_h) *
				(m_scroll_px / max_scroll);
		driver->draw2DRectangle(COL_TITLE, core::rect<s32>(tx0, (s32)tpos,
				tx1, (s32)(tpos + thumb_h)));
	}
}

void GUILuantiPlusMenu::drawServerDetails(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	const f32 u = L.u;
	drawNine(driver, m_card_dark, L.details, 18, nullptr, u);
	const s32 padx = (s32)(0.24f * u);
	core::rect<s32> in = L.details;
	in.UpperLeftCorner.X += padx;
	in.UpperLeftCorner.Y += (s32)(0.10f * u);
	in.LowerRightCorner.X -= padx;
	in.LowerRightCorner.Y -= (s32)(0.08f * u);
	if (in.getHeight() <= 0 || in.getWidth() <= 0)
		return;
	const ServerEntry *s = (m_sel_server >= 0 && m_sel_server < (int)m_servers.size()) ?
			&m_servers[m_sel_server] : nullptr;
	if (!s) {
		drawString(driver, &in, T("Select a server to see its description."),
				in.UpperLeftCorner.X, in.UpperLeftCorner.Y + (s32)(0.10f * u),
				fontPx(u, 0.78f), false, COL_MUTED, false);
		return;
	}
	std::string head = s->name;
	if (!s->description.empty())
		head += "  -  " + s->description;
	else
					head += "  -  " + T("No description.");
	const unsigned int px = fontPx(u, 0.78f);
	auto lines = wrapText(head, px, false, in.getWidth());
	s32 y = in.UpperLeftCorner.Y;
	for (size_t i = 0; i < lines.size() && i < 2; i++) {
		if (y + (s32)(0.34f * u) > in.LowerRightCorner.Y)
			break;
		drawString(driver, &in, lines[i], in.UpperLeftCorner.X, y, px, false,
				i == 0 ? COL_TITLE : COL_BODY, false);
		y += (s32)(0.36f * u);
	}
}

void GUILuantiPlusMenu::drawWorldList(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	const f32 u = L.u;
	drawNine(driver, m_card_tex, L.list, 20, nullptr, u);
	const s32 pad = (s32)(0.10f * u);
	core::rect<s32> inner = L.list;
	inner.UpperLeftCorner.X += pad;
	inner.UpperLeftCorner.Y += pad;
	inner.LowerRightCorner.X -= pad;
	inner.LowerRightCorner.Y -= pad;

	if (m_worlds.empty()) {
		const std::string msg =
				T("No worlds yet. Tap New world to create one.");
		auto lines = wrapText(msg, fontPx(u, 0.80f), false,
				inner.getWidth() - (s32)(0.8f * u));
		s32 y = inner.UpperLeftCorner.Y +
				(inner.getHeight() - (s32)lines.size() * (s32)(0.44f * u)) / 2;
		for (const auto &ln : lines) {
			drawStringCentered(driver, &inner, ln,
					core::rect<s32>(inner.UpperLeftCorner.X, y,
							inner.LowerRightCorner.X,
							y + (s32)(0.44f * u)),
					fontPx(u, 0.80f), false, COL_MUTED);
			y += (s32)(0.44f * u);
		}
		return;
	}

	const s32 row_h = (s32)m_row_h;
	const int total = (int)m_worlds.size();
	const int first = std::max(0, (int)(m_scroll_px / (f32)row_h));
	const f32 frac = m_scroll_px - (f32)first * (f32)row_h;
	s32 y = inner.UpperLeftCorner.Y - (s32)frac;
	for (int i = first; i < total && y < inner.LowerRightCorner.Y; i++, y += row_h) {
		const WorldEntry &w = m_worlds[i];
		if (y + row_h <= inner.UpperLeftCorner.Y + 1)
			continue;
		const s32 row_top = std::max(y + 2, inner.UpperLeftCorner.Y);
		const s32 row_bot = std::min(y + row_h - 3, inner.LowerRightCorner.Y);
		if (row_bot <= row_top)
			continue;
		const bool sel = (i == m_sel_world);
		const core::rect<s32> rr(inner.UpperLeftCorner.X, row_top,
				inner.LowerRightCorner.X, row_bot);
		if (sel) {
			driver->draw2DRectangle(COL_ROW_SEL, rr);
			driver->draw2DRectangle(COL_TITLE, core::rect<s32>(
					rr.UpperLeftCorner.X, rr.UpperLeftCorner.Y,
					rr.UpperLeftCorner.X + std::max<s32>(3, (s32)(0.06f * u)),
					rr.LowerRightCorner.Y));
		} else if (i > first && y - 1 >= inner.UpperLeftCorner.Y) {
			driver->draw2DRectangle(COL_ROW_LINE, core::rect<s32>(
					rr.UpperLeftCorner.X + (s32)(0.14f * u), y - 1,
					rr.LowerRightCorner.X - (s32)(0.14f * u), y));
		}
		const s32 clip_top = std::max(y, inner.UpperLeftCorner.Y);
		const s32 clip_bot = std::min(y + row_h, inner.LowerRightCorner.Y);
		if (clip_bot <= clip_top)
			continue;
		const s32 tx = inner.UpperLeftCorner.X + (s32)(0.22f * u);
		core::rect<s32> tclip(tx, clip_top, inner.LowerRightCorner.X - (s32)(0.2f * u),
				clip_bot);
		drawString(driver, &tclip, w.name, tx, y + (s32)(0.07f * u),
				fontPx(u, 0.86f), true, sel ? COL_TITLE : COL_BODY);
		drawString(driver, &tclip, T("Game: ") + (w.game.empty() ? w.gameid : w.game),
				tx, y + (s32)(0.42f * u), fontPx(u, 0.64f), false,
				sel ? COL_BODY : COL_MUTED);
	}

	const f32 total_h = (f32)total * (f32)row_h;
	const f32 vis_h = (f32)inner.getHeight();
	if (total_h > vis_h) {
		const s32 tx1 = inner.LowerRightCorner.X - std::max<s32>(4, (s32)(0.06f * u));
		const s32 tx0 = tx1 - std::max<s32>(3, (s32)(0.05f * u));
		driver->draw2DRectangle(video::SColor(40, 255, 255, 255),
				core::rect<s32>(tx0, inner.UpperLeftCorner.Y, tx1,
						inner.LowerRightCorner.Y));
		const f32 thumb_h = std::max((f32)inner.getHeight() * vis_h / total_h,
				(f32)(0.5f * u));
		const f32 max_scroll = std::max(1.0f, total_h - vis_h);
		const f32 tpos = inner.UpperLeftCorner.Y +
				(f32)(inner.getHeight() - (s32)thumb_h) *
				(m_scroll_px / max_scroll);
		driver->draw2DRectangle(COL_TITLE, core::rect<s32>(tx0, (s32)tpos,
				tx1, (s32)(tpos + thumb_h)));
	}
}

void GUILuantiPlusMenu::drawContentScreen(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	const f32 u = L.u;

	// Package list
	drawNine(driver, m_card_tex, L.list, 20, nullptr, u);
	const s32 pad = (s32)(0.10f * u);
	core::rect<s32> inner = L.list;
	inner.UpperLeftCorner.X += pad;
	inner.UpperLeftCorner.Y += pad;
	inner.LowerRightCorner.X -= pad;
	inner.LowerRightCorner.Y -= pad;

	if (m_pkgs.empty()) {
		std::string msg;
		if (m_pkg_kind == 0)
			msg = T("No games installed. Tap Browse ContentDB to install one.");
		else if (m_pkg_kind == 1)
			msg = T("No mods installed. Tap Browse ContentDB to install one.");
		else
			msg = T("No texture packs installed. Tap Browse ContentDB to install one.");
		auto lines = wrapText(msg, fontPx(u, 0.76f), false,
				inner.getWidth() - (s32)(0.6f * u));
		s32 y = inner.UpperLeftCorner.Y +
				(inner.getHeight() - (s32)lines.size() * (s32)(0.42f * u)) / 2;
		for (const auto &ln : lines) {
			drawStringCentered(driver, &inner, ln,
					core::rect<s32>(inner.UpperLeftCorner.X, y,
							inner.LowerRightCorner.X,
							y + (s32)(0.42f * u)),
					fontPx(u, 0.76f), false, COL_MUTED);
			y += (s32)(0.42f * u);
		}
	} else {
		const s32 row_h = (s32)m_row_h;
		const int total = (int)m_pkgs.size();
		const int first = std::max(0, (int)(m_scroll_px / (f32)row_h));
		const f32 frac = m_scroll_px - (f32)first * (f32)row_h;
		s32 y = inner.UpperLeftCorner.Y - (s32)frac;
		for (int i = first; i < total && y < inner.LowerRightCorner.Y;
				i++, y += row_h) {
			const PkgEntry &p = m_pkgs[i];
			if (y + row_h <= inner.UpperLeftCorner.Y + 1)
				continue;
			const s32 row_top = std::max(y + 2, inner.UpperLeftCorner.Y);
			const s32 row_bot = std::min(y + row_h - 3, inner.LowerRightCorner.Y);
			if (row_bot <= row_top)
				continue;
			const bool sel = (i == m_sel_pkg);
			const core::rect<s32> rr(inner.UpperLeftCorner.X, row_top,
					inner.LowerRightCorner.X, row_bot);
			if (sel) {
				driver->draw2DRectangle(COL_ROW_SEL, rr);
				driver->draw2DRectangle(COL_TITLE, core::rect<s32>(
						rr.UpperLeftCorner.X, rr.UpperLeftCorner.Y,
						rr.UpperLeftCorner.X + std::max<s32>(3, (s32)(0.06f * u)),
						rr.LowerRightCorner.Y));
			} else if (i > first && y - 1 >= inner.UpperLeftCorner.Y) {
				driver->draw2DRectangle(COL_ROW_LINE, core::rect<s32>(
						rr.UpperLeftCorner.X + (s32)(0.12f * u), y - 1,
						rr.LowerRightCorner.X - (s32)(0.12f * u), y));
			}
			const s32 clip_top = std::max(y, inner.UpperLeftCorner.Y);
			const s32 clip_bot = std::min(y + row_h, inner.LowerRightCorner.Y);
			if (clip_bot <= clip_top)
				continue;
			const s32 tx = inner.UpperLeftCorner.X + (s32)(0.18f * u);
			core::rect<s32> tclip(tx, clip_top,
					inner.LowerRightCorner.X - (s32)(0.85f * u), clip_bot);
			drawString(driver, &tclip, p.title, tx, y + (s32)(0.07f * u),
					fontPx(u, 0.84f), true, sel ? COL_TITLE : COL_BODY);
			std::string sub = p.author.empty() ? p.name : (p.name + " - " + p.author);
			if (m_pkg_kind == 2 && p.enabled && p.order > 0)
				sub += "   #" + std::to_string(p.order);
			drawString(driver, &tclip, sub, tx, y + (s32)(0.42f * u),
					fontPx(u, 0.62f), false, sel ? COL_BODY : COL_MUTED);
			core::rect<s32> bclip(inner.UpperLeftCorner.X + inner.getWidth() -
					(s32)(0.85f * u), clip_top, inner.LowerRightCorner.X, clip_bot);
			if (m_pkg_kind == 2) {
				drawStringRight(driver, &bclip, p.enabled ? "ON" : "OFF",
						rr.LowerRightCorner.X - (s32)(0.14f * u),
						y + (s32)(0.12f * u), fontPx(u, 0.58f), true,
						p.enabled ? COL_TITLE : COL_FAINT);
			} else if (p.is_modpack) {
				drawStringRight(driver, &bclip, "PACK",
						rr.LowerRightCorner.X - (s32)(0.14f * u),
						y + (s32)(0.12f * u), fontPx(u, 0.54f), true, COL_MUTED);
			}
		}

		const f32 total_h = (f32)total * (f32)row_h;
		const f32 vis_h = (f32)inner.getHeight();
		if (total_h > vis_h) {
			const s32 tx1 = inner.LowerRightCorner.X -
					std::max<s32>(4, (s32)(0.06f * u));
			const s32 tx0 = tx1 - std::max<s32>(3, (s32)(0.05f * u));
			driver->draw2DRectangle(video::SColor(40, 255, 255, 255),
					core::rect<s32>(tx0, inner.UpperLeftCorner.Y, tx1,
							inner.LowerRightCorner.Y));
			const f32 thumb_h = std::max((f32)inner.getHeight() * vis_h / total_h,
					(f32)(0.5f * u));
			const f32 max_scroll = std::max(1.0f, total_h - vis_h);
			const f32 tpos = inner.UpperLeftCorner.Y +
					(f32)(inner.getHeight() - (s32)thumb_h) *
					(m_scroll_px / max_scroll);
			driver->draw2DRectangle(COL_TITLE, core::rect<s32>(tx0, (s32)tpos,
					tx1, (s32)(tpos + thumb_h)));
		}
	}

	// Details panel
	drawNine(driver, m_card_dark, L.details, 18, nullptr, u);
	const s32 dpad = (s32)(0.34f * u);
	core::rect<s32> din = L.details;
	din.UpperLeftCorner.X += dpad;
	din.UpperLeftCorner.Y += dpad;
	din.LowerRightCorner.X -= dpad;
	din.LowerRightCorner.Y -= dpad;
	if (m_sel_pkg < 0 || m_sel_pkg >= (int)m_pkgs.size()) {
		const std::string msg = T("Select an item to see its details.");
		auto lines = wrapText(msg, fontPx(u, 0.78f), false, din.getWidth());
		s32 y = din.UpperLeftCorner.Y +
				(din.getHeight() - (s32)lines.size() * (s32)(0.42f * u)) / 2;
		for (const auto &ln : lines) {
			drawStringCentered(driver, &din, ln,
					core::rect<s32>(din.UpperLeftCorner.X, y,
							din.LowerRightCorner.X, y + (s32)(0.42f * u)),
					fontPx(u, 0.78f), false, COL_MUTED);
			y += (s32)(0.42f * u);
		}
		return;
	}
	const PkgEntry &p = m_pkgs[m_sel_pkg];
	s32 dy = din.UpperLeftCorner.Y;
	{
		auto tl = wrapText(p.title, fontPx(u, 0.96f), true, din.getWidth());
		for (const auto &ln : tl) {
			drawString(driver, &din, ln, din.UpperLeftCorner.X, dy,
					fontPx(u, 0.96f), true, COL_TITLE);
			dy += (s32)(0.48f * u);
		}
	}
	{
		std::string meta = p.name;
		if (!p.author.empty())
			meta += "  -  " + p.author;
		drawString(driver, &din, meta, din.UpperLeftCorner.X, dy,
				fontPx(u, 0.62f), false, COL_MUTED);
		dy += (s32)(0.42f * u);
	}
	if (m_pkg_kind == 2) {
		drawString(driver, &din, T(p.enabled ? "Enabled" : "Disabled"),
				din.UpperLeftCorner.X, dy, fontPx(u, 0.62f), true,
				p.enabled ? COL_TITLE : COL_FAINT);
		dy += (s32)(0.38f * u);
	}
	dy += (s32)(0.14f * u);
	driver->draw2DRectangle(COL_LINE, core::rect<s32>(din.UpperLeftCorner.X,
			dy, din.LowerRightCorner.X, dy + 1));
	dy += (s32)(0.22f * u);
	std::string desc = p.description;
	if (desc.empty())
		desc = T("No description.");
	auto lines = wrapText(desc, fontPx(u, 0.72f), false, din.getWidth());
	for (const auto &ln : lines) {
		if (dy + (s32)(0.36f * u) > din.LowerRightCorner.Y)
			break;
		drawString(driver, &din, ln, din.UpperLeftCorner.X, dy,
				fontPx(u, 0.72f), false, COL_BODY, false);
		dy += (s32)(0.36f * u);
	}
}

void GUILuantiPlusMenu::drawButtons(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	for (const auto &b : L.buttons) {
		const bool hover = b.rect.isPointInside(m_pointer);
		video::ITexture *tex = nullptr;
		if (b.primary)
			tex = hover ? m_btn_primary_hover : m_btn_primary;
		else
			tex = hover ? m_btn_ghost_hover : m_btn_ghost;
		drawNine(driver, tex, b.rect, 12, nullptr, L.u);
		drawStringCentered(driver, nullptr, b.label, b.rect,
				fontPx(L.u, b.small ? 0.78f : 0.90f), true,
				b.primary ? video::SColor(255, 5, 5, 5) : COL_BTN_TEXT);
	}
}

void GUILuantiPlusMenu::drawOverlay(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	if (m_confirm == Confirm::None && !m_new_world)
		return;
	const Layout &L = m_layout;
	const f32 u = L.u;
	const v2u32 size = L.screensize;
	driver->draw2DRectangle(video::SColor(170, 5, 5, 5),
			core::rect<s32>(0, 0, (s32)size.X, (s32)size.Y));
	drawNine(driver, m_card_tex, L.overlay, 20, nullptr, u);

	if (m_confirm != Confirm::None) {
		const core::rect<s32> &ov = L.overlay;
		const s32 px = ov.UpperLeftCorner.X + (s32)(0.42f * u);
		const s32 py = ov.UpperLeftCorner.Y + (s32)(0.32f * u);
		std::string title = T("Delete this world?");
		std::string msg = T("This removes the world from this device. This cannot be undone.");
		if (m_confirm == Confirm::UninstallPkg) {
			title = T("Uninstall this package?");
			msg = T("The package files will be removed from this device.");
			if (m_sel_pkg >= 0 && m_sel_pkg < (int)m_pkgs.size())
				msg = "\"" + m_pkgs[m_sel_pkg].title +
						T("\" will be removed from this device.");
		}
		drawString(driver, nullptr, title, px, py, fontPx(u, 1.26f), true,
				COL_TITLE);
		auto lines = wrapText(msg, fontPx(u, 0.82f), false,
				ov.getWidth() - (s32)(0.84f * u));
		s32 y = ov.UpperLeftCorner.Y + (s32)(1.12f * u);
		for (const auto &ln : lines) {
			drawString(driver, nullptr, ln, px, y, fontPx(u, 0.82f), false,
					COL_BODY);
			y += (s32)(0.38f * u);
		}
	} else if (m_new_world) {
		const core::rect<s32> &ov = L.overlay;
		const s32 px = ov.UpperLeftCorner.X + (s32)(0.42f * u);
		drawString(driver, nullptr, T("New world"), px,
				ov.UpperLeftCorner.Y + (s32)(0.30f * u), fontPx(u, 1.22f), true,
				COL_TITLE);
		drawField(driver, Field::NewWorldName, T("WORLD NAME"), T("My world"), false);
		// Game chooser
		const core::rect<s32> &row = L.overlay_sub;
		drawString(driver, nullptr, "GAME", px,
				row.UpperLeftCorner.Y - (s32)(0.26f * u), fontPx(u, 0.58f), true,
				COL_MUTED);
		std::string gtitle = "(no game installed)";
		if (!m_games.empty() && m_new_game_idx >= 0 &&
				m_new_game_idx < (int)m_games.size())
			gtitle = m_games[m_new_game_idx].title;
		const s32 gx = px;
		const s32 gmax = row.getWidth() - (s32)(1.50f * u);
		const unsigned int gpx = fontPx(u, 0.84f);
		gui::IGUIFont *gf = getFontPx(gpx, true);
		s32 gsx = gx;
		if (gf) {
			const s32 tw = (s32)gf->getDimension(utf8_to_wide(gtitle).c_str()).Width;
			if (tw > gmax)
				gsx = gx - (tw - gmax);
		}
		core::rect<s32> gclip(row.UpperLeftCorner.X, row.UpperLeftCorner.Y,
				row.UpperLeftCorner.X + gmax, row.LowerRightCorner.Y);
		drawString(driver, &gclip, gtitle, gsx,
				row.UpperLeftCorner.Y + (s32)(0.10f * u), gpx, true, COL_TITLE);
	}
}

void GUILuantiPlusMenu::drawFade(video::IVideoDriver *driver, u64 now)
{
	const s32 W = (s32)m_layout.screensize.X;
	const s32 H = (s32)m_layout.screensize.Y;
	const u64 elapsed = (now >= m_fade_start_ms) ? (now - m_fade_start_ms) : 0;
	const u64 dur = 280;
	if (elapsed < dur) {
		const f32 t = (f32)elapsed / (f32)dur;
		const s32 a = (s32)(110.0f * (1.0f - t) * (1.0f - t));
		if (a > 0)
			driver->draw2DRectangle(video::SColor(a, 5, 5, 5),
					core::rect<s32>(0, 0, W, H));
	}
}

void GUILuantiPlusMenu::drawContent(video::IVideoDriver *driver, u64 now)
{
	const Layout &L = m_layout;
	const f32 u = L.u;
	const auto &defs = sections();
	if (m_section < 0 || m_section >= (int)defs.size())
		return;
	const SectionDef &def = defs[m_section];
	const s32 cx = L.content.UpperLeftCorner.X;
	const s32 cy = L.content.UpperLeftCorner.Y;
	const s32 cw = L.content.getWidth();

	// Heading and subtitle.
	{
		const unsigned int hpx = fontPx(u, 2.0f);
		const s32 maxw = cw - (s32)(0.2f * u);
		gui::IGUIFont *hf = getFontPx(hpx, true);
		std::string heading = def.heading;
		if (hf) {
			const s32 tw = (s32)hf->getDimension(utf8_to_wide(heading).c_str()).Width;
			if (tw > maxw) {
				while (heading.size() > 1 &&
						(s32)hf->getDimension(utf8_to_wide(heading).c_str()).Width > maxw)
					heading.pop_back();
				heading += ".";
			}
		}
		drawString(driver, nullptr, heading, cx, cy,
				hpx, true, COL_TITLE);
		const s32 sub_y = (m_section == 0 || m_section == 4) ?
				(s32)(0.94f * u) : (s32)(0.82f * u);
		drawString(driver, nullptr, def.subtitle, cx, cy + sub_y,
				fontPx(u, 0.86f), false, COL_MUTED);
	}

	if (m_section == 0 || m_section == 4) {
		// Info cards.
		const s32 card_x0 = cx, card_x1 = cx + cw;
		if (m_section == 0) {
			core::rect<s32> c1(card_x0, cy + (s32)(1.50f * u), card_x1,
					cy + (s32)(4.00f * u));
			drawNine(driver, m_card_tex, c1, 20, nullptr, u);
			s32 ty = c1.UpperLeftCorner.Y + (s32)(0.30f * u);
			const s32 tx = c1.UpperLeftCorner.X + (s32)(0.40f * u);
			drawString(driver, nullptr, def.card1_title, tx, ty,
					fontPx(u, 1.02f), true, COL_TITLE);
			ty += (s32)(0.62f * u);
			for (const std::string &line : def.card1) {
				auto lines = wrapText(line, fontPx(u, 0.76f), false,
						c1.getWidth() - (s32)(0.9f * u));
				for (const auto &ln : lines) {
					drawString(driver, nullptr, ln, tx, ty,
							fontPx(u, 0.76f), false, COL_BODY);
					ty += (s32)(0.38f * u);
				}
				ty += (s32)(0.06f * u);
			}
			core::rect<s32> c2(card_x0, cy + (s32)(4.12f * u), card_x1,
					cy + (s32)(6.30f * u));
			drawNine(driver, m_card_tex, c2, 20, nullptr, u);
			ty = c2.UpperLeftCorner.Y + (s32)(0.28f * u);
			drawString(driver, nullptr, def.card2_title, tx, ty,
					fontPx(u, 1.02f), true, COL_TITLE);
			ty += (s32)(0.62f * u);
			for (const std::string &line : def.card2) {
				auto lines = wrapText(line, fontPx(u, 0.76f), false,
						c2.getWidth() - (s32)(0.9f * u));
				for (const auto &ln : lines) {
					drawString(driver, nullptr, ln, tx, ty,
							fontPx(u, 0.76f), false, COL_BODY);
					ty += (s32)(0.38f * u);
				}
				ty += (s32)(0.04f * u);
			}
		} else {
			core::rect<s32> c1(card_x0, cy + (s32)(1.50f * u), card_x1,
					cy + (s32)(6.28f * u));
			drawNine(driver, m_card_tex, c1, 20, nullptr, u);
			s32 ty = c1.UpperLeftCorner.Y + (s32)(0.26f * u);
			const s32 tx = c1.UpperLeftCorner.X + (s32)(0.40f * u);
			drawString(driver, nullptr, def.card1_title, tx, ty,
					fontPx(u, 1.02f), true, COL_TITLE);
			ty += (s32)(0.58f * u);
			const unsigned int cpx = fontPx(u, 0.58f);
			LPShots &shotsAbout = LPShots::get();
			const int totalShots = shotsAbout.count();
			const size_t ncred = (size_t)std::max(0, shotsAbout.bundledCount());
			const s32 col_gap = (s32)(0.35f * u);
			const s32 col_w = (c1.getWidth() - (s32)(0.80f * u) - col_gap) / 2;
			const size_t half = (ncred + 1) / 2;
			for (size_t col = 0; col < 2; col++) {
				s32 y = ty;
				const s32 x = tx + (s32)col * (col_w + col_gap);
				for (size_t i = col * half; i < ncred && i < (col + 1) * half; i++) {
					auto lines = wrapText(shotsAbout.creditLine((int)i), cpx, false, col_w);
					for (const auto &ln : lines) {
						if (y + (s32)(0.26f * u) > c1.LowerRightCorner.Y -
								(s32)(0.25f * u))
							break;
						drawString(driver, nullptr, ln, x, y, cpx, false,
								COL_BODY, false);
						y += (s32)(0.275f * u);
					}
					y += (s32)(0.07f * u);
				}
			}
			drawString(driver, nullptr,
					fmtgettext("%d game screenshots: %d bundled, the others are loaded from Wikimedia Commons when shown (cached, 10 files max). All credits are in the README.",
						totalShots, shotsAbout.bundledCount()),
					tx, c1.LowerRightCorner.Y - (s32)(0.36f * u), cpx, false,
					COL_MUTED, false);
		}
		// Updater status line under the Classic / Update buttons.
		if (m_section == 0 || m_section == 4) {
			std::string uline;
			if (m_update_state == "available" && !m_update_version.empty())
				uline = T("Update available: ") + m_update_version;
			else if (m_update_state == "downloading")
				uline = T("Downloading update: ") +
						std::to_string(m_update_progress) + "%";
			else if (m_update_state == "ready")
				uline = T("Update downloaded. Tap Install update.");
			else if (m_update_state == "permission")
				uline = T("Allow installs from this app, then tap Install update.");
			else if (m_update_state == "uptodate")
				uline = T("LuaCraft is up to date.");
			else if (m_update_state == "error")
				uline = T("Update check failed. ") + m_update_error;
			if (!uline.empty()) {
				core::rect<s32> uclip(cx, cy + (s32)(7.30f * u),
						m_layout.content.LowerRightCorner.X,
						cy + (s32)(8.15f * u));
				auto ulines = wrapText(uline, fontPx(u, 0.70f), false,
						uclip.getWidth());
				s32 uy = uclip.UpperLeftCorner.Y;
				for (const auto &ln : ulines) {
					if (uy + (s32)(0.34f * u) > uclip.LowerRightCorner.Y)
						break;
					drawString(driver, &uclip, ln, cx, uy, fontPx(u, 0.70f),
							false, COL_MUTED);
					uy += (s32)(0.32f * u);
				}
			}
		}
		// Classic button drawn directly (it is not in the button list).
		drawNine(driver, m_btn_ghost, L.classic, 12, nullptr, u);
		drawStringCentered(driver, nullptr, T("Open classic menu (temporary)"),
				L.classic, fontPx(u, 0.90f), true, COL_BTN_TEXT);
	} else if (m_section == 1) {
		drawServerList(driver, now);
		drawServerDetails(driver, now);
		drawField(driver, Field::Search, "", T("Search a server..."), false);
		drawField(driver, Field::Name, T("NAME"), T("Player name"), false);
		drawField(driver, Field::Address, T("ADDRESS"), "server.example.org", false);
		drawField(driver, Field::Port, T("PORT"), "30000", false);
		drawField(driver, Field::Password, T("PASSWORD"), T("optional"), true);
	} else if (m_section == 2) {
		drawWorldList(driver, now);
		drawField(driver, Field::Name, T("NAME"), T("Player name"), false);
		drawField(driver, Field::Port, T("HOST PORT"), "30000", false);
	} else if (m_section == 3) {
		drawContentScreen(driver, now);
	}

	// Transient notice above the action buttons.
	if (!m_notice.empty() && now < m_notice_until && L.notice_y > 0) {
		drawString(driver, nullptr, m_notice, cx, L.notice_y, fontPx(u, 0.78f),
				true, COL_TITLE);
	}
}

void GUILuantiPlusMenu::drawMenu()
{
	video::IVideoDriver *driver = Environment->getVideoDriver();
	if (!driver)
		return;
	const v2u32 size = driver->getScreenSize();
	if (size != m_layout.screensize || m_layout.u <= 0.0f)
		regenerateGui(size);
	if (!m_assets_loaded)
		loadAssets(driver);

	const u64 now = porting::getTimeMs();
	pollAsync(now);
	pollUpdate(now);

	if (m_settings_open) {
		driver->draw2DRectangle(video::SColor(255, 5, 5, 5),
				core::rect<s32>(0, 0, (s32)size.X, (s32)size.Y));
		drawBackground(driver, now);
		drawSettings(driver, now);
		drawFade(driver, now);
		return;
	}

	driver->draw2DRectangle(video::SColor(255, 5, 5, 5),
			core::rect<s32>(0, 0, (s32)size.X, (s32)size.Y));
	drawBackground(driver, now);
	drawChrome(driver, now);
	drawContent(driver, now);
	// Short reveal animation when changing section: the content area brightens
	// from dark (no full-screen flash).
	if (m_content_anim_ms > 0 && now >= m_content_anim_ms) {
		const u64 dur = 260;
		const u64 elapsed = now - m_content_anim_ms;
		if (elapsed < dur) {
			const f32 t = (f32)elapsed / (f32)dur;
			const int a = (int)(115.0f * (1.0f - t) * (1.0f - t));
			if (a > 0) {
				core::rect<s32> r = m_layout.content;
				r.UpperLeftCorner.X -= (s32)(0.15f * m_layout.u);
				r.LowerRightCorner.X += (s32)(0.15f * m_layout.u);
				driver->draw2DRectangle(video::SColor(a, 5, 5, 5), r);
			}
		}
	}
	drawOverlay(driver, now);
	drawButtons(driver, now);
	drawFade(driver, now);
}

std::string GUILuantiPlusMenu::updateButtonLabel() const
{
	if (m_update_state == "checking")
		return T("Checking for updates...");
	if (m_update_state == "available") {
		if (m_update_version.empty())
			return T("Download update");
		return T("Download update") + " " + m_update_version;
	}
	if (m_update_state == "downloading")
		return T("Downloading update") + " " +
				std::to_string(m_update_progress) + "%";
	if (m_update_state == "ready" || m_update_state == "permission")
		return T("Install update");
	if (m_update_state == "error")
		return T("Retry update check");
	if (m_update_state == "uptodate")
		return T("Up to date");
	return T("Check for updates");
}

void GUILuantiPlusMenu::pollUpdate(u64 now)
{
#ifndef __ANDROID__
	(void)now;
	return;
#else
	if (!m_update_started) {
		m_update_started = true;
		m_update_url = g_settings->get("lp_update_url");
		if (m_update_url.empty())
			m_update_url = "https://api.github.com/repos/lucas76-max/"
					"LuaCraft/releases/latest";
		m_update_state = "checking";
		m_update_version.clear();
		m_update_error.clear();
		m_update_progress = 0;
		porting::updateCheck(m_update_url);
		m_update_next_poll_ms = now + 500;
		return;
	}
	if (now < m_update_next_poll_ms)
		return;
	m_update_next_poll_ms = now + 500;
	const std::string st = porting::updateStatus();
	Json::Value root;
	if (!parseJson(st, root) || !root.isObject())
		return;
	const std::string prev = m_update_state;
	m_update_state = jsonStr(root, "state", "idle");
	m_update_version = jsonStr(root, "version_name");
	m_update_error = jsonStr(root, "error");
	m_update_progress = jsonInt(root, "progress", 0);
	if (m_update_state != prev && !m_update_state.empty()) {
		if (m_update_state == "available")
			showNotice(m_update_version.empty() ?
					T("Update available") :
					fmtgettext("Update available: %s", m_update_version.c_str()));
		else if (m_update_state == "ready")
			showNotice(T("Update downloaded. Tap Install update."));
		computeLayout(m_layout.screensize);
	}
#endif
}

bool GUILuantiPlusMenu::handleGamepad(const SEvent &event, u64 now)
{
	const GamepadButton b = event.GamepadButtonEvent.Button;
	if (m_edit_field != Field::None) {
		if (b == GamepadButton::EAST)
			m_edit_field = Field::None;
		return true;
	}
	if (m_settings_open) {
		if (b == GamepadButton::EAST || b == GamepadButton::START) {
			closeSettings();
		} else if (b == GamepadButton::DPAD_DOWN) {
			m_set_right_scroll = std::clamp(m_set_right_scroll +
					(f32)(0.8f * m_layout.u), 0.0f, m_set_right_max);
		} else if (b == GamepadButton::DPAD_UP) {
			m_set_right_scroll = std::clamp(m_set_right_scroll -
					(f32)(0.8f * m_layout.u), 0.0f, m_set_right_max);
		} else if (b == GamepadButton::DPAD_LEFT ||
				b == GamepadButton::DPAD_RIGHT) {
			if (!m_set_pages.empty()) {
				int curp = 0;
				for (size_t i = 0; i < m_set_pages.size(); i++) {
					if (m_set_pages[i].id == m_set_page)
						curp = (int)i;
				}
				const int n = (int)m_set_pages.size();
				curp = ((curp + (b == GamepadButton::DPAD_RIGHT ? 1 : -1)) %
						n + n) % n;
				settingsActionOne("page_" + m_set_pages[curp].id);
			}
		}
		return true;
	}
	if (m_confirm != Confirm::None || m_new_world) {
		if (b == GamepadButton::SOUTH) {
			if (m_new_world)
				handleAction("ov_create", now);
			else
				handleAction("ov_confirm", now);
			return true;
		}
		if (b == GamepadButton::EAST) {
			handleAction("ov_cancel", now);
			return true;
		}
		return true;
	}
	if (b == GamepadButton::DPAD_UP || b == GamepadButton::DPAD_DOWN) {
		if (m_section >= 1 && m_section <= 3 && rowCount() > 0) {
			int cur = -1;
			if (m_section == 1) {
				auto it = std::find(m_server_view.begin(),
						m_server_view.end(), m_sel_server);
				if (it != m_server_view.end())
					cur = (int)(it - m_server_view.begin());
			} else if (m_section == 2) {
				cur = m_sel_world;
			} else {
				cur = m_sel_pkg;
			}
			int nxt = cur + (b == GamepadButton::DPAD_DOWN ? 1 : -1);
			if (cur < 0)
				nxt = 0;
			nxt = std::clamp(nxt, 0, rowCount() - 1);
			selectRow(nxt, now);
			scrollToRow(nxt);
		}
		return true;
	}
	if (b == GamepadButton::DPAD_LEFT || b == GamepadButton::DPAD_RIGHT) {
		const int n = (int)sections().size();
		int s = m_section + (b == GamepadButton::DPAD_RIGHT ? 1 : -1);
		s = ((s % n) + n) % n;
		switchSection(s);
		return true;
	}
	if (b == GamepadButton::SOUTH) {
		if (m_section == 0 || m_section == 4) {
			if (m_update_state == "available" ||
					m_update_state == "ready" ||
					m_update_state == "permission")
				handleAction("update", now);
		} else if (m_section == 1) {
			handleAction("join", now);
		} else if (m_section == 2) {
			handleAction("play", now);
		}
		return true;
	}
	if (b == GamepadButton::EAST) {
		if (m_section != 0)
			switchSection(0);
		return true;
	}
	if (b == GamepadButton::START) {
		openSettings();
		return true;
	}
	return false;
}
// ---------------------------------------------------------------------------
// LuaCraft: native Settings screen
// ---------------------------------------------------------------------------

void GUILuantiPlusMenu::openSettings()
{
	m_settings_open = true;
	m_set_loaded = false;
	m_set_query.clear();
	m_set_right_scroll = 0.0f;
	m_set_left_scroll = 0.0f;
	m_set_edit_mode = 0;
	m_set_edit_idx = -1;
	m_set_edit_value.clear();
	m_set_drag = 0;
	m_edit_field = Field::None;
	refreshSettings();
	computeLayout(m_layout.screensize);
}

void GUILuantiPlusMenu::closeSettings()
{
	m_settings_open = false;
	m_set_edit_mode = 0;
	m_set_edit_idx = -1;
	m_set_drag = 0;
	m_set_hits.clear();
	computeLayout(m_layout.screensize);
	refreshData(false);
}

void GUILuantiPlusMenu::refreshSettings(const std::string &query, bool use_query)
{
	if (use_query)
		m_set_query = query;
	Json::Value arg(Json::objectValue);
	if (use_query)
		arg["query"] = m_set_query;
	std::string out;
	if (!callLua("settings_model", toJson(arg), &out))
		return;
	Json::Value root;
	if (!parseJson(out, root) || !root.isObject())
		return;
	const std::string prev_page = m_set_page;
	const std::string prev_query = m_set_query;
	m_set_pages.clear();
	m_set_items.clear();
	m_set_page.clear();
	m_set_page_title.clear();
	if (root["page"].isObject()) {
		m_set_page = jsonStr(root["page"], "id");
		m_set_page_title = jsonStr(root["page"], "title");
	}
	m_set_advanced = jsonBool(root, "advanced", false);
	m_set_technical = jsonBool(root, "technical", false);
	const Json::Value &pages = root["pages"];
	if (pages.isArray()) {
		for (const auto &p : pages) {
			SetPage sp;
			sp.id = jsonStr(p, "id");
			sp.title = jsonStr(p, "title");
			sp.section = jsonStr(p, "section");
			m_set_pages.push_back(sp);
		}
	}
	const Json::Value &items = root["items"];
	if (items.isArray()) {
		for (const auto &it : items) {
			if (!it.isObject())
				continue;
			SetItem s;
			s.kind = jsonStr(it, "kind");
			s.name = jsonStr(it, "name");
			s.type = jsonStr(it, "type");
			s.label = jsonStr(it, "label");
			s.desc = jsonStr(it, "desc");
			s.text = jsonStr(it, "text");
			s.action = jsonStr(it, "action");
			s.default_text = jsonStr(it, "default_text");
			s.idx = jsonInt(it, "idx", 0);
			s.selected = jsonInt(it, "selected", 1);
			s.min = (float)it.get("min", 0.0).asDouble();
			s.max = (float)it.get("max", 0.0).asDouble();
			s.step = (float)it.get("step", 1.0).asDouble();
			s.primary = jsonBool(it, "primary", false);
			s.has_value = jsonBool(it, "has_value", false);
			if (s.kind == "setting" && s.type == "bool")
				s.bool_value = jsonBool(it, "value", false);
			else if (s.kind == "setting" && (s.type == "int" || s.type == "float")) {
				if (it["value"].isNumeric())
					s.value = std::to_string(it["value"].asInt64());
				else
					s.value = jsonStr(it, "value");
			} else
				s.value = jsonStr(it, "value");
			if (s.kind == "setting" && s.type == "key" && s.value.empty())
				s.value = "";
			const Json::Value &opts = it["options"];
			if (opts.isArray()) {
				for (const auto &o : opts) {
					SetOpt so;
					so.label = jsonStr(o, "label");
					so.value = jsonStr(o, "value");
					so.active = jsonBool(o, "active", false);
					s.options.push_back(so);
				}
			}
			const Json::Value &vals = it["values"];
			if (vals.isArray()) {
				for (const auto &o : vals) {
					SetOpt so;
					so.label = jsonStr(o, "label");
					so.value = jsonStr(o, "value");
					s.options.push_back(so);
				}
			}
			const Json::Value &poss = it["possible"];
			if (poss.isArray()) {
				for (const auto &p : poss) {
					SetFlagOpt fo;
					fo.name = jsonStr(p, "name");
					fo.label = jsonStr(p, "label");
					fo.on = jsonBool(p, "on", false);
					s.possible.push_back(fo);
				}
			}
			s.intro = jsonStr(it, "intro");
			s.note = jsonStr(it, "note");
			s.toggle_label = jsonStr(it, "toggle_label");
			s.unavailable_text = jsonStr(it, "unavailable_text");
			s.empty_text = jsonStr(it, "empty_text");
			s.confirm_text = jsonStr(it, "confirm_text");
			s.delete_label = jsonStr(it, "delete_label");
			s.cancel_label = jsonStr(it, "cancel_label");
			s.remember = jsonBool(it, "remember", false);
			s.available = jsonBool(it, "available", false);
			const Json::Value &ents = it["entries"];
			if (ents.isArray()) {
				for (const auto &e : ents) {
					SetLoginEntry le;
					le.idx = jsonInt(e, "idx", 0);
					le.address = jsonStr(e, "address");
					le.name = jsonStr(e, "name");
					le.port = jsonInt(e, "port", 30000);
					le.accounts = jsonInt(e, "accounts", 1);
					le.pending = jsonBool(e, "pending", false);
					s.entries.push_back(le);
				}
			}
			m_set_items.push_back(s);
		}
	}
	if (m_set_page != prev_page || m_set_query != prev_query)
		m_set_right_scroll = 0.0f;
	m_set_loaded = true;
}

void GUILuantiPlusMenu::settingsAction(
		const std::vector<std::pair<std::string, std::string>> &fields)
{
	Json::Value fobj(Json::objectValue);
	for (const auto &f : fields)
		fobj[f.first] = f.second;
	Json::Value arg(Json::objectValue);
	arg["fields"] = fobj;
	callLua("settings_action", toJson(arg));
	refreshSettings();
}

void GUILuantiPlusMenu::settingsActionOne(const std::string &key,
		const std::string &value)
{
	settingsAction({{key, value}});
}

void GUILuantiPlusMenu::startSetEdit(int mode, int idx, const std::string &value)
{
	m_set_edit_mode = mode;
	m_set_edit_idx = idx;
	m_set_edit_value = value;
	m_set_drag = 0;
#ifdef __ANDROID__
	if (!porting::hasPhysicalKeyboardAndroid()) {
		m_jni_field_name = "lp_set";
		porting::showTextInputDialog("", value, 2);
	} else {
		m_jni_field_name.clear();
	}
#endif
}

void GUILuantiPlusMenu::applySetEdit(const std::string &value)
{
	const int mode = m_set_edit_mode;
	const int idx = m_set_edit_idx;
	m_set_edit_mode = 0;
	m_set_edit_idx = -1;
	m_set_edit_value.clear();
	if (mode == 1) {
		refreshSettings(trimStr(value), true);
		return;
	}
	if (mode == 2) {
		for (const auto &it : m_set_items) {
			if (it.kind != "setting" || it.idx != idx)
				continue;
			const std::string v = trimStr(value);
			if (it.type == "v3f") {
				const std::string key = "lp_v3f_" + it.name;
				settingsAction({{key, v}, {"key_enter_field", key}});
			} else {
				settingsAction({{it.name, v}, {"set_" + it.name, "true"}});
			}
			return;
		}
	}
}

bool GUILuantiPlusMenu::handleSettingsKey(const SEvent &event)
{
	if (event.EventType != EET_KEY_INPUT_EVENT)
		return false;
	if (!event.KeyInput.PressedDown)
		return true;
	const EKEY_CODE key = event.KeyInput.Key;
	if (m_set_edit_mode != 0) {
		if (key == KEY_ESCAPE) {
			m_set_edit_mode = 0;
			m_set_edit_idx = -1;
			m_set_edit_value.clear();
#ifdef __ANDROID__
			m_jni_field_name.clear();
#endif
			return true;
		}
		if (key == KEY_RETURN) {
			applySetEdit(m_set_edit_value);
			return true;
		}
		if (key == KEY_BACK) {
			if (!m_set_edit_value.empty()) {
				size_t p = m_set_edit_value.size() - 1;
				while (p > 0 && ((unsigned char)m_set_edit_value[p] & 0xC0) == 0x80)
					p--;
				m_set_edit_value.erase(p);
			}
			return true;
		}
		const wchar_t ch = event.KeyInput.Char;
		if (ch >= 32 && ch != 127 && m_set_edit_value.size() < 200) {
			m_set_edit_value += wide_to_utf8(std::wstring(1, ch));
		}
		return true;
	}
	if (key == KEY_ESCAPE) {
		closeSettings();
		return true;
	}
	return false;
}

bool GUILuantiPlusMenu::handleSettingsPress(const core::position2d<s32> &pos,
		u64 now)
{
	(void)now;
	for (const auto &h : m_set_hits) {
		if (!h.rect.isPointInside(pos))
			continue;
		if (h.type == 0) {
			if (h.action == "back") {
				closeSettings();
			} else if (!h.action.empty()) {
				settingsActionOne(h.action);
			}
		} else if (h.type == 2) {
			startSetEdit(1, -1, m_set_query);
		} else if (h.type == 1) {
			for (const auto &it : m_set_items) {
				if (it.kind == "setting" && it.idx == h.idx) {
					startSetEdit(2, h.idx, it.value);
					break;
				}
			}
		}
		return true;
	}
	if (m_set_content_rect.isPointInside(pos)) {
		m_set_drag = 2;
		m_set_drag_moved = false;
		m_set_drag_start_y = pos.Y;
		m_set_drag_start_scroll = m_set_right_scroll;
		return true;
	}
	if (m_set_left_rect.isPointInside(pos)) {
		m_set_drag = 1;
		m_set_drag_moved = false;
		m_set_drag_start_y = pos.Y;
		m_set_drag_start_scroll = m_set_left_scroll;
		return true;
	}
	return true;
}

void GUILuantiPlusMenu::setButton(video::IVideoDriver *driver,
		const core::rect<s32> &r, const std::string &label, bool primary,
		bool hover, unsigned int px, const core::rect<s32> *clip)
{
	video::ITexture *tex = nullptr;
	if (primary)
		tex = hover ? m_btn_primary_hover : m_btn_primary;
	else
		tex = hover ? m_btn_ghost_hover : m_btn_ghost;
	drawNine(driver, tex, r, 12, clip, m_layout.u);
	drawStringCentered(driver, clip, label, r, px, true,
			primary ? video::SColor(255, 5, 5, 5) : COL_BTN_TEXT);
}

void GUILuantiPlusMenu::setFieldBox(video::IVideoDriver *driver,
		const core::rect<s32> &r, const std::string &text, bool editing,
		const core::rect<s32> *clip, bool centered)
{
	drawNine(driver, m_field_tex, r, 14, clip, m_layout.u);
	if (editing) {
		driver->draw2DRectangle(video::SColor(255, 255, 255, 255),
				core::rect<s32>(r.UpperLeftCorner.X + (s32)(0.14f * m_layout.u),
						r.LowerRightCorner.Y - (s32)(0.05f * m_layout.u),
						r.LowerRightCorner.X - (s32)(0.14f * m_layout.u),
						r.LowerRightCorner.Y - (s32)(0.02f * m_layout.u)));
	}
	std::string shown = text;
	if (editing)
		shown += "|";
	const unsigned int px = fontPx(m_layout.u, 0.84f);
	if (centered) {
		core::rect<s32> inner = r;
		inner.UpperLeftCorner.X += (s32)(0.08f * m_layout.u);
		inner.LowerRightCorner.X -= (s32)(0.08f * m_layout.u);
		drawStringCentered(driver, clip, shown, inner, px, true, COL_TITLE);
		return;
	}
	const unsigned int th = textHeight("Ag", px, false);
	const s32 ty = r.UpperLeftCorner.Y + (r.getHeight() - (s32)th) / 2 -
			(s32)(0.02f * m_layout.u);
	core::rect<s32> tc = r;
	tc.UpperLeftCorner.X += (s32)(0.16f * m_layout.u);
	tc.LowerRightCorner.X -= (s32)(0.16f * m_layout.u);
	if (clip) {
		tc.UpperLeftCorner.Y = std::max(tc.UpperLeftCorner.Y, clip->UpperLeftCorner.Y);
		tc.LowerRightCorner.Y = std::min(tc.LowerRightCorner.Y, clip->LowerRightCorner.Y);
	}
	drawString(driver, &tc, shown, tc.UpperLeftCorner.X, ty, px, false, COL_TITLE, false);
}

void GUILuantiPlusMenu::drawSettings(video::IVideoDriver *driver, u64 now)
{
	(void)now;
	const Layout &L = m_layout;
	const f32 u = L.u;
	const s32 W = (s32)L.screensize.X;
	const s32 mx = L.ox + (s32)(0.44f * u);
	const s32 right = W - (s32)(0.45f * u);
	const s32 top = L.oy + (s32)(0.42f * u);
	m_set_hits.clear();

	drawString(driver, nullptr, T("Settings"), mx, top, fontPx(u, 2.0f), true,
			COL_TITLE);

	// Search field, top right.
	{
		const s32 sw = (s32)(5.4f * u), sh = (s32)(0.78f * u);
		const s32 sx = right - sw, sy = top + (s32)(0.12f * u);
		m_set_search_rect = core::rect<s32>(sx, sy, sx + sw, sy + sh);
		const bool editing = (m_set_edit_mode == 1);
		std::string stext = editing ? m_set_edit_value : m_set_query;
		if (stext.empty() && !editing)
			stext = T("Search settings...");
		setFieldBox(driver, m_set_search_rect, stext, editing);
		SetHit h;
		h.rect = m_set_search_rect;
		h.type = 2;
		m_set_hits.push_back(h);
	}

	// Cards geometry.
	const s32 body_top = L.oy + (s32)(1.92f * u);
	const s32 foot_h = (s32)(0.82f * u);
	const s32 foot_y = L.oy + (s32)(9.02f * u);
	const s32 body_bot = foot_y - (s32)(0.30f * u);
	const s32 body_h = body_bot - body_top;
	const s32 lw = (s32)(4.15f * u);
	const core::rect<s32> left_card(mx, body_top, mx + lw, body_bot);
	m_set_left_rect = left_card;
	drawNine(driver, m_card_tex, left_card, 20, nullptr, u);
	const core::rect<s32> lclip(mx + (s32)(0.16f * u), body_top + (s32)(0.16f * u),
			mx + lw - (s32)(0.18f * u), body_bot - (s32)(0.16f * u));

	// Left: settings pages grouped by section.
	{
		const s32 g = (s32)(0.12f * u);
		const s32 bh = (s32)(0.66f * u);
		const s32 bpx = fontPx(u, 0.86f);
		const s32 spx = fontPx(u, 0.60f);
		f32 cur = 0.0f;
		std::string last_section;
		for (size_t i = 0; i < m_set_pages.size(); i++) {
			const SetPage &p = m_set_pages[i];
			if (p.section != last_section) {
				if (i > 0)
					cur += (f32)(0.12f * u);
				const s32 ly = lclip.UpperLeftCorner.Y + (s32)cur -
						(s32)m_set_left_scroll;
				drawString(driver, &lclip, p.section,
						lclip.UpperLeftCorner.X + (s32)(0.14f * u), ly,
						spx, true, COL_MUTED, false);
				cur += (f32)(textHeight("Ag", spx, true) + (s32)(0.16f * u));
				last_section = p.section;
			}
			const s32 by = lclip.UpperLeftCorner.Y + (s32)cur -
					(s32)m_set_left_scroll;
			const core::rect<s32> br(lclip.UpperLeftCorner.X,
					by + (s32)(0.06f * u),
					lclip.LowerRightCorner.X - (s32)(0.04f * u),
					by + (s32)(0.06f * u) + bh);
			const bool active = (p.id == m_set_page);
			const bool hover = br.isPointInside(m_pointer);
			setButton(driver, br, p.title, active, hover, bpx, &lclip);
			if (br.LowerRightCorner.Y > lclip.UpperLeftCorner.Y &&
					br.UpperLeftCorner.Y < lclip.LowerRightCorner.Y) {
				SetHit h;
				h.rect = br;
				h.action = "page_" + p.id;
				m_set_hits.push_back(h);
			}
			cur += (f32)(bh + g) + (f32)(0.10f * u);
		}
		if (m_set_pages.empty()) {
			drawString(driver, &lclip, T("No results"),
					lclip.UpperLeftCorner.X + (s32)(0.14f * u),
					lclip.UpperLeftCorner.Y, bpx, false, COL_MUTED, false);
		}
		m_set_left_max = std::max(0.0f, cur - (f32)lclip.getHeight());
		m_set_left_scroll = std::clamp(m_set_left_scroll, 0.0f, m_set_left_max);
		if (m_set_left_max > 0.0f) {
			const f32 frac = (f32)lclip.getHeight() /
					((f32)lclip.getHeight() + m_set_left_max);
			const s32 bar_w = std::max<s32>(2, (s32)(0.06f * u));
			const s32 bar_h = (s32)((f32)lclip.getHeight() * frac);
			const s32 bar_y = lclip.UpperLeftCorner.Y +
					(s32)((f32)(lclip.getHeight() - bar_h) *
						(m_set_left_max > 0.0f ?
							m_set_left_scroll / m_set_left_max : 0.0f));
			driver->draw2DRectangle(video::SColor(110, 255, 255, 255),
					core::rect<s32>(left_card.LowerRightCorner.X - bar_w - 2,
						bar_y, left_card.LowerRightCorner.X - 2, bar_y + bar_h));
		}
	}

	// Right: the selected page.
	const s32 rx = mx + lw + (s32)(0.35f * u);
	const core::rect<s32> right_card(rx, body_top, right, body_bot);
	drawNine(driver, m_card_tex, right_card, 20, nullptr, u);

	const std::string title = m_set_page_title.empty() ?
			T("No results") : m_set_page_title;
	drawString(driver, nullptr, title, rx + (s32)(0.36f * u),
			body_top + (s32)(0.26f * u), fontPx(u, 1.55f), true, COL_TITLE);
	{
		const s32 ly = body_top + (s32)(1.02f * u);
		driver->draw2DRectangle(COL_ROW_LINE,
				core::rect<s32>(rx + (s32)(0.36f * u), ly,
					right - (s32)(0.36f * u), ly + 1));
	}

	const core::rect<s32> cclip(rx + (s32)(0.38f * u), body_top + (s32)(1.14f * u),
			right - (s32)(0.38f * u), body_bot - (s32)(0.18f * u));
	m_set_content_rect = cclip;
	const s32 x0 = cclip.UpperLeftCorner.X;
	const s32 cw = cclip.getWidth() - (s32)(0.16f * u);
	const s32 gap = (s32)(0.14f * u);
	auto baseY = [&](f32 cur) -> s32 {
		return cclip.UpperLeftCorner.Y + (s32)cur - (s32)m_set_right_scroll;
	};
	auto addHit = [&](const core::rect<s32> &r, int type,
			const std::string &action, int idx) {
		if (r.LowerRightCorner.Y <= cclip.UpperLeftCorner.Y ||
				r.UpperLeftCorner.Y >= cclip.LowerRightCorner.Y)
			return;
		SetHit h;
		h.rect = r;
		h.type = type;
		h.action = action;
		h.idx = idx;
		m_set_hits.push_back(h);
	};
	auto lineH = [&](unsigned int px, bool bold) -> s32 {
		return (s32)textHeight("Ag", px, bold) + (s32)(0.10f * u);
	};
	auto drawLines = [&](const std::vector<std::string> &lines, s32 x, s32 y,
			unsigned int px, bool bold, video::SColor col) -> s32 {
		const s32 lh = lineH(px, bold);
		for (const auto &ln : lines) {
			drawString(driver, &cclip, ln, x, y, px, bold, col, false);
			y += lh;
		}
		return y;
	};
	auto drawRowLine = [&](f32 cur) {
		const s32 ly = baseY(cur);
		if (ly > cclip.UpperLeftCorner.Y && ly < cclip.LowerRightCorner.Y)
			driver->draw2DRectangle(COL_ROW_LINE,
					core::rect<s32>(x0, ly, x0 + cw, ly + 1));
	};

	const s32 bpx = fontPx(u, 0.86f);
	const s32 spx = fontPx(u, 0.72f);
	const s32 tpx = fontPx(u, 0.98f);
	const s32 hpx = fontPx(u, 1.02f);
	const s32 btn_h = (s32)(0.72f * u);
	const s32 rs = (s32)(0.54f * u);

	f32 cur = (f32)(0.06f * u);
	for (const SetItem &it : m_set_items) {
		if (it.kind == "heading") {
			cur += (f32)(0.18f * u);
			drawString(driver, &cclip, it.text, x0, baseY(cur), hpx, true,
					COL_TITLE, false);
			cur += (f32)lineH(hpx, true) + (f32)(0.08f * u);
			drawRowLine(cur);
			cur += (f32)(0.16f * u);
		} else if (it.kind == "note") {
			const s32 y = baseY(cur);
			const auto lines = wrapText(it.note, bpx, false, cw);
			cur += (f32)(drawLines(lines, x0, y, bpx, false, COL_BODY) - y);
			cur += (f32)(0.14f * u);
		} else if (it.kind == "button") {
			const s32 y = baseY(cur);
			s32 yy = y;
			if (!it.desc.empty()) {
				const auto lines = wrapText(it.desc, bpx, false, cw);
				yy = drawLines(lines, x0, yy, bpx, false, COL_BODY);
				yy += (s32)(0.08f * u);
			}
			s32 bw = (s32)textWidth(it.label, bpx, true) + (s32)(1.10f * u);
			bw = std::max<s32>(bw, (s32)(3.0f * u));
			const core::rect<s32> br(x0, yy, x0 + bw, yy + btn_h);
			setButton(driver, br, it.label, it.primary,
					br.isPointInside(m_pointer), bpx, &cclip);
			addHit(br, 0,
					it.action == "touch_layout" ? "lp_touch_edit" : it.name, -1);
			cur += (f32)(yy - y) + (f32)(btn_h + 0.22f * u);
		} else if (it.kind == "view_range") {
			const s32 y = baseY(cur);
			const s32 ctrl_w = std::min<s32>((s32)(4.6f * u), (s32)(cw * 0.42f));
			const s32 ctrl_x = x0 + cw - ctrl_w;
			const s32 tw = ctrl_x - gap - x0;
			const auto llines = wrapText(it.label, tpx, true, tw);
			s32 ty = drawLines(llines, x0, y, tpx, true, COL_TITLE);
			if (!it.desc.empty()) {
				const auto dl = wrapText(it.desc, spx, false, tw);
				ty = drawLines(dl, x0, ty + (s32)(0.04f * u), spx, false,
						COL_MUTED);
			}
			s32 sy = y + (s32)(0.06f * u);
			const s32 sq = (s32)(0.68f * u);
			const core::rect<s32> minus(ctrl_x, sy, ctrl_x + sq, sy + sq);
			const core::rect<s32> plus(ctrl_x + ctrl_w - sq, sy,
					ctrl_x + ctrl_w, sy + sq);
			setButton(driver, minus, "-", false,
					minus.isPointInside(m_pointer), bpx, &cclip);
			setButton(driver, plus, "+", false,
					plus.isPointInside(m_pointer), bpx, &cclip);
			drawStringCentered(driver, &cclip, it.value,
					core::rect<s32>(ctrl_x + sq, sy,
						ctrl_x + ctrl_w - sq, sy + sq),
					tpx, true, COL_TITLE);
			addHit(minus, 0, "lp_view_minus", -1);
			addHit(plus, 0, "lp_view_plus", -1);
			const s32 rowEnd = std::max(ty, sy + sq);
			cur += (f32)(rowEnd - y) + (f32)(0.18f * u);
			drawRowLine(cur);
			cur += (f32)(0.14f * u);
		} else if (it.kind == "choices") {
			const s32 y = baseY(cur);
			drawString(driver, &cclip, it.label, x0, y, tpx, true,
					COL_TITLE, false);
			s32 yy = y + lineH(tpx, true) + (s32)(0.08f * u);
			s32 bx = x0;
			for (size_t k = 0; k < it.options.size(); k++) {
				const SetOpt &o = it.options[k];
				s32 w = (s32)textWidth(o.label, spx, true) + (s32)(0.80f * u);
				w = std::max<s32>(w, (s32)(1.5f * u));
				if (bx > x0 && bx + w > x0 + cw) {
					bx = x0;
					yy += btn_h + (s32)(0.10f * u);
				}
				const core::rect<s32> br(bx, yy, bx + w, yy + btn_h);
				setButton(driver, br, o.label, o.active,
						br.isPointInside(m_pointer), spx, &cclip);
				const char *prefix = "lp_ui_scale_";
				if (it.action == "touch_size")
					prefix = "lp_touch_size_";
				else if (it.action == "touch_opacity")
					prefix = "lp_touch_opacity_";
				addHit(br, 0, std::string(prefix) + std::to_string(k + 1), -1);
				bx += w + gap;
			}
			yy += btn_h;
			if (!it.note.empty()) {
				const auto nl = wrapText(it.note, bpx, false, cw);
				yy = drawLines(nl, x0, yy + (s32)(0.06f * u), bpx, false,
						COL_FAINT);
			}
			cur += (f32)(yy - y) + (f32)(0.20f * u);
			drawRowLine(cur);
			cur += (f32)(0.14f * u);
		} else if (it.kind == "language") {
			const s32 y = baseY(cur);
			s32 yy = y;
			{
				const auto il = wrapText(it.intro, bpx, false, cw);
				yy = drawLines(il, x0, yy, bpx, false, COL_BODY);
				yy += (s32)(0.10f * u);
			}
			for (size_t k = 0; k < it.options.size(); k++) {
				const SetOpt &o = it.options[k];
				if (o.value != "")
					continue;
				const core::rect<s32> br(x0, yy, x0 + cw, yy + btn_h);
				setButton(driver, br, o.label, o.active,
						br.isPointInside(m_pointer), bpx, &cclip);
				addHit(br, 0, "lp_lang_" + std::to_string(k + 1), -1);
				yy += btn_h + (s32)(0.10f * u);
				break;
			}
			const int cols = (cw >= (s32)(11.0f * u)) ? 3 : 2;
			const s32 col_gap = (s32)(0.12f * u);
			const s32 bw = (cw - (cols - 1) * col_gap) / cols;
			int col = 0;
			for (size_t k = 0; k < it.options.size(); k++) {
				const SetOpt &o = it.options[k];
				if (o.value == "")
					continue;
				const s32 bx = x0 + col * (bw + col_gap);
				const core::rect<s32> br(bx, yy, bx + bw, yy + btn_h);
				setButton(driver, br, o.label, o.active,
						br.isPointInside(m_pointer), spx, &cclip);
				addHit(br, 0, "lp_lang_" + std::to_string(k + 1), -1);
				col++;
				if (col >= cols) {
					col = 0;
					yy += btn_h + (s32)(0.10f * u);
				}
			}
			if (col > 0)
				yy += btn_h + (s32)(0.10f * u);
			if (!it.note.empty()) {
				const auto nl = wrapText(it.note, bpx, false, cw);
				yy = drawLines(nl, x0, yy, bpx, false, COL_FAINT);
			}
			cur += (f32)(yy - y) + (f32)(0.20f * u);
			drawRowLine(cur);
			cur += (f32)(0.14f * u);
		} else if (it.kind == "logins") {
			const s32 y = baseY(cur);
			s32 yy = y;
			{
				const auto il = wrapText(it.intro, bpx, false, cw);
				yy = drawLines(il, x0, yy, bpx, false, COL_BODY);
				yy += (s32)(0.10f * u);
			}
			{
				const s32 bw = std::min<s32>(cw, (s32)(10.0f * u));
				const core::rect<s32> br(x0, yy, x0 + bw, yy + btn_h);
				setButton(driver, br, it.toggle_label, it.remember,
						br.isPointInside(m_pointer), bpx, &cclip);
				addHit(br, 0, "lp_remember_toggle", -1);
				yy += btn_h + (s32)(0.18f * u);
			}
			if (!it.available) {
				const auto nl = wrapText(it.unavailable_text, bpx, false, cw);
				yy = drawLines(nl, x0, yy, bpx, false, COL_MUTED);
			} else if (it.entries.empty()) {
				const auto nl = wrapText(it.empty_text, bpx, false, cw);
				yy = drawLines(nl, x0, yy, bpx, false, COL_MUTED);
			} else {
				const s32 eh = (s32)(0.92f * u);
				const s32 del_w = (s32)(1.9f * u);
				for (const SetLoginEntry &e : it.entries) {
					const s32 card_h = e.pending ?
							(s32)(2.10f * u) : (s32)(1.28f * u);
					const core::rect<s32> card(x0, yy, x0 + cw, yy + card_h);
					drawNine(driver, m_card_dark, card, 16, &cclip, u);
					drawString(driver, &cclip,
							e.address + ":" + std::to_string(e.port),
							x0 + (s32)(0.20f * u), yy + (s32)(0.14f * u),
							tpx, true, COL_TITLE, false);
					std::string sub = e.name.empty() ? "-" : e.name;
					if (e.accounts > 1)
						sub += "  (" + std::to_string(e.accounts) +
								" " + T("accounts") + ")";
					drawString(driver, &cclip, sub,
							x0 + (s32)(0.20f * u), yy + (s32)(0.64f * u),
							spx, false, COL_MUTED, false);
					if (e.pending) {
						drawString(driver, &cclip, it.confirm_text,
								x0 + (s32)(0.20f * u),
								yy + (s32)(1.16f * u), bpx, true,
								COL_TITLE, false);
						const s32 bw = (s32)(1.9f * u);
						const s32 by = yy + (s32)(1.36f * u);
						const core::rect<s32> yes(x0 + cw -
								(s32)(0.20f * u) - bw, by,
								x0 + cw - (s32)(0.20f * u), by + eh);
						const core::rect<s32> no(yes.UpperLeftCorner.X - gap - bw,
								by, yes.UpperLeftCorner.X - gap, by + eh);
						setButton(driver, no, it.cancel_label, false,
								no.isPointInside(m_pointer), spx, &cclip);
						setButton(driver, yes, it.delete_label, true,
								yes.isPointInside(m_pointer), spx, &cclip);
						addHit(no, 0, "lp_login_del_no", -1);
						addHit(yes, 0, "lp_login_del_yes", -1);
					} else {
						const core::rect<s32> del(x0 + cw -
								(s32)(0.20f * u) - del_w,
								yy + (s32)(0.30f * u),
								x0 + cw - (s32)(0.20f * u),
								yy + (s32)(0.30f * u) + eh);
						setButton(driver, del, it.delete_label, false,
								del.isPointInside(m_pointer), spx, &cclip);
						addHit(del, 0,
								"lp_login_del_" + std::to_string(e.idx), -1);
					}
					yy += card_h + (s32)(0.12f * u);
				}
			}
			cur += (f32)(yy - y) + (f32)(0.18f * u);
			drawRowLine(cur);
			cur += (f32)(0.14f * u);
		} else if (it.kind == "setting") {
			const bool has_reset = it.has_value;
			const s32 reset_x = x0 + cw - rs;
			const s32 ctrl_right = x0 + cw - (has_reset ? rs + gap : 0);
			const s32 ctrl_w = std::clamp((s32)(cw * 0.40f),
					(s32)(3.2f * u), (s32)(5.4f * u));
			const s32 ctrl_x = ctrl_right - ctrl_w;
			const s32 text_w = std::max<s32>((s32)(2.0f * u),
					ctrl_x - gap - x0);

			if (it.type == "flags") {
				const s32 y = baseY(cur);
				s32 yy = y;
				const auto ll = wrapText(it.label, tpx, true, cw);
				yy = drawLines(ll, x0, yy, tpx, true, COL_TITLE);
				if (!it.desc.empty()) {
					const auto dl = wrapText(it.desc, spx, false, cw);
					yy = drawLines(dl, x0, yy + (s32)(0.02f * u), spx,
							false, COL_MUTED);
				}
				yy += (s32)(0.10f * u);
				s32 bx = x0;
				for (const SetFlagOpt &o : it.possible) {
					s32 w = (s32)textWidth(o.label, spx, true) +
							(s32)(0.80f * u);
					w = std::max<s32>(w, (s32)(1.5f * u));
					if (bx > x0 && bx + w > x0 + cw) {
						bx = x0;
						yy += btn_h + (s32)(0.10f * u);
					}
					const core::rect<s32> br(bx, yy, bx + w, yy + btn_h);
					setButton(driver, br, o.label, o.on,
							br.isPointInside(m_pointer), spx, &cclip);
					addHit(br, 0, "lp_flag_" + it.name + "_" + o.name, -1);
					bx += w + gap;
				}
				yy += btn_h + (s32)(0.10f * u);
				if (has_reset) {
					const core::rect<s32> rr(x0 + cw - rs,
							yy + (s32)(0.04f * u),
							x0 + cw, yy + (s32)(0.04f * u) + rs);
					setButton(driver, rr, "x", false,
							rr.isPointInside(m_pointer), spx, &cclip);
					addHit(rr, 0,
							"reset_" + std::to_string(it.idx), -1);
					yy += rs + (s32)(0.08f * u);
				}
				cur += (f32)(yy - y) + (f32)(0.14f * u);
				drawRowLine(cur);
				cur += (f32)(0.14f * u);
				continue;
			}

			// Standard row: label and description on the left, control on
			// the right, reset icon next to it.
			const s32 y = baseY(cur);
			const auto label_lines = wrapText(it.label, tpx, true, text_w);
			const std::vector<std::string> desc_lines = it.desc.empty() ?
					std::vector<std::string>() :
					wrapText(it.desc, spx, false, text_w);
			s32 left_h = (s32)label_lines.size() * lineH(tpx, true);
			if (!desc_lines.empty())
				left_h += (s32)(0.02f * u) +
						(s32)desc_lines.size() * lineH(spx, false);
			s32 ctrl_h = btn_h;
			if (it.type == "key")
				ctrl_h = std::max<s32>(btn_h,
						(s32)wrapText(it.value, spx, false, ctrl_w).size() *
						lineH(spx, false));
			const s32 row_h = std::max(left_h, ctrl_h) + (s32)(0.24f * u);
			const s32 mid_y = y + (s32)(0.12f * u) +
					(row_h - (s32)(0.24f * u) - ctrl_h) / 2;
			const s32 mid_x = mid_y + (ctrl_h - btn_h) / 2;
			const s32 text_top = y + (s32)(0.12f * u) +
					std::max<s32>(0, (ctrl_h - left_h) / 2);

			s32 ty = drawLines(label_lines, x0, text_top, tpx, true, COL_TITLE);
			if (!desc_lines.empty()) {
				ty = drawLines(desc_lines, x0, ty + (s32)(0.02f * u), spx,
						false, COL_MUTED);
			}

			if (has_reset) {
				const core::rect<s32> rr(reset_x, mid_x, reset_x + rs,
						mid_x + rs);
				setButton(driver, rr, "x", false,
						rr.isPointInside(m_pointer), spx, &cclip);
				addHit(rr, 0, "reset_" + std::to_string(it.idx), -1);
			}

			if (it.type == "bool") {
				const s32 bw = std::min<s32>((s32)(1.8f * u), ctrl_w);
				const core::rect<s32> br(ctrl_x + ctrl_w - bw, mid_x,
						ctrl_x + ctrl_w, mid_x + btn_h);
				setButton(driver, br, it.bool_value ? T("Enabled") :
						T("Disabled"), it.bool_value,
						br.isPointInside(m_pointer), spx, &cclip);
				addHit(br, 0, "lp_bool_" + it.name, -1);
			} else if (it.type == "enum") {
				const s32 sq = (s32)(0.62f * u);
				const core::rect<s32> prev(ctrl_x, mid_x, ctrl_x + sq,
						mid_x + btn_h);
				const core::rect<s32> next(ctrl_x + ctrl_w - sq, mid_x,
						ctrl_x + ctrl_w, mid_x + btn_h);
				setButton(driver, prev, "<", false,
						prev.isPointInside(m_pointer), bpx, &cclip);
				setButton(driver, next, ">", false,
						next.isPointInside(m_pointer), bpx, &cclip);
				std::string cur_label;
				const int sel = it.selected - 1;
				if (sel >= 0 && sel < (int)it.options.size())
					cur_label = it.options[sel].label;
				drawStringCentered(driver, &cclip, cur_label,
						core::rect<s32>(ctrl_x + sq, mid_x,
							ctrl_x + ctrl_w - sq, mid_x + btn_h),
						spx, true, COL_TITLE);
				addHit(prev, 0, "lp_enum_prev_" + it.name, -1);
				addHit(next, 0, "lp_enum_next_" + it.name, -1);
			} else if (it.type == "int" || it.type == "float") {
				const s32 sq = (s32)(0.62f * u);
				const core::rect<s32> minus(ctrl_x, mid_x, ctrl_x + sq,
						mid_x + btn_h);
				const core::rect<s32> plus(ctrl_x + ctrl_w - sq, mid_x,
						ctrl_x + ctrl_w, mid_x + btn_h);
				setButton(driver, minus, "-", false,
						minus.isPointInside(m_pointer), bpx, &cclip);
				setButton(driver, plus, "+", false,
						plus.isPointInside(m_pointer), bpx, &cclip);
				const s32 fx = ctrl_x + sq + (s32)(0.08f * u);
				const s32 fw = ctrl_w - 2 * sq - (s32)(0.16f * u);
				const core::rect<s32> fr(fx, mid_x, fx + fw, mid_x + btn_h);
				const bool editing = (m_set_edit_mode == 2 &&
						m_set_edit_idx == it.idx);
				setFieldBox(driver, fr, editing ? m_set_edit_value :
						it.value, editing, &cclip, true);
				addHit(minus, 0, "lp_num_minus_" + it.name, -1);
				addHit(plus, 0, "lp_num_plus_" + it.name, -1);
				addHit(fr, 1, "", it.idx);
			} else if (it.type == "string" || it.type == "path" ||
					it.type == "filepath") {
				const core::rect<s32> fr(ctrl_x, mid_x, ctrl_x + ctrl_w,
						mid_x + btn_h);
				const bool editing = (m_set_edit_mode == 2 &&
						m_set_edit_idx == it.idx);
				setFieldBox(driver, fr, editing ? m_set_edit_value :
						it.value, editing, &cclip);
				addHit(fr, 1, "", it.idx);
			} else if (it.type == "v3f") {
				const core::rect<s32> fr(ctrl_x, mid_x, ctrl_x + ctrl_w,
						mid_x + btn_h);
				const bool editing = (m_set_edit_mode == 2 &&
						m_set_edit_idx == it.idx);
				setFieldBox(driver, fr, editing ? m_set_edit_value :
						it.value, editing, &cclip, true);
				addHit(fr, 1, "", it.idx);
			} else if (it.type == "noise_params_2d" ||
					it.type == "noise_params_3d") {
				const s32 bw = std::min<s32>((s32)(1.8f * u), ctrl_w);
				const core::rect<s32> br(ctrl_x + ctrl_w - bw, mid_x,
						ctrl_x + ctrl_w, mid_x + btn_h);
				setButton(driver, br, T("Edit"), false,
						br.isPointInside(m_pointer), spx, &cclip);
				addHit(br, 0, "edit_" + it.name, -1);
			} else if (it.type == "key") {
				const auto vl = wrapText(it.value, spx, false, ctrl_w);
				s32 vy = mid_y + (btn_h - (s32)vl.size() *
						lineH(spx, false)) / 2;
				if (vy < mid_y)
					vy = mid_y;
				for (const auto &ln : vl) {
					drawStringRight(driver, &cclip, ln, ctrl_x + ctrl_w,
							vy, spx, false, COL_BODY, false);
					vy += lineH(spx, false);
				}
			} else {
				const auto vl = wrapText(it.value, spx, false, ctrl_w);
				s32 vy = mid_y;
				for (const auto &ln : vl) {
					drawStringRight(driver, &cclip, ln, ctrl_x + ctrl_w,
							vy, spx, false, COL_BODY, false);
					vy += lineH(spx, false);
				}
			}
			cur += (f32)row_h;
			drawRowLine(cur);
			cur += (f32)(0.06f * u);
		}
	}
	cur += (f32)(0.20f * u);
	m_set_right_max = std::max(0.0f, cur - (f32)cclip.getHeight());
	m_set_right_scroll = std::clamp(m_set_right_scroll, 0.0f, m_set_right_max);
	if (m_set_right_max > 0.0f) {
		const f32 frac = std::max(0.08f,
				(f32)cclip.getHeight() / (f32)(cclip.getHeight() +
					(s32)m_set_right_max));
		const s32 bar_w = std::max<s32>(2, (s32)(0.06f * u));
		const s32 bar_h = std::max<s32>((s32)(0.4f * u),
				(s32)((f32)cclip.getHeight() * frac));
		const s32 bx = right - (s32)(0.20f * u);
		const s32 bar_y = cclip.UpperLeftCorner.Y +
				(s32)((f32)(cclip.getHeight() - bar_h) *
					(m_set_right_scroll / m_set_right_max));
		driver->draw2DRectangle(video::SColor(110, 255, 255, 255),
				core::rect<s32>(bx, bar_y, bx + bar_w, bar_y + bar_h));
	}

	// Footer: back, advanced settings, technical names.
	{
		const s32 fpx = fontPx(u, 0.86f);
		auto footBtn = [&](const std::string &id, const std::string &label,
				bool primary, s32 x, s32 *next_x) {
			s32 w = (s32)textWidth(label, fpx, true) + (s32)(1.0f * u);
			w = std::max<s32>(w, (s32)(2.0f * u));
			const core::rect<s32> br(x, foot_y, x + w, foot_y + foot_h);
			setButton(driver, br, label, primary,
					br.isPointInside(m_pointer), fpx);
			SetHit h;
			h.rect = br;
			h.action = id;
			m_set_hits.push_back(h);
			if (next_x)
				*next_x = x + w + (s32)(0.22f * u);
		};
		s32 bx = mx;
		footBtn("back", T("Back"), false, bx, &bx);
		footBtn("lp_toggle_advanced", T("Advanced settings"), m_set_advanced,
				bx, &bx);
		footBtn("lp_toggle_technical", T("Technical names"), m_set_technical,
				bx, &bx);
		drawStringRight(driver, nullptr, "LuaCraft  -  Luanti 5.18.1",
				right, foot_y + (s32)(0.26f * u), fontPx(u, 0.62f), false,
				COL_FAINT);
	}
	(void)body_h;
}
