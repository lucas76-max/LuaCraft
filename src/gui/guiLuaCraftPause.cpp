// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "guiLuaCraftPause.h"

#include "client/fontengine.h"
#include "client/renderingengine.h"
#include "config.h"
#include "gettext.h"
#include "mainmenumanager.h"
#include "porting.h"
#include "settings.h"

#include <IGUIEnvironment.h>
#include <IGUIFont.h>
#include <IVideoDriver.h>

#include <algorithm>
#include <cmath>

namespace {

f32 lpUiScale()
{
	f32 s = g_settings->getFloat("lp_ui_scale", 0.7f, 1.4f);
	if (!(s > 0.0f))
		s = 1.0f;
	return std::clamp(s, 0.7f, 1.4f);
}

unsigned int fontPx(f32 u, f32 mult)
{
	return (unsigned int)std::max(9.0f,
			u * 0.345f * mult * lpUiScale());
}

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

void drawString(video::IVideoDriver *driver, const std::string &text, s32 x,
		s32 y, unsigned int px, bool bold, video::SColor color)
{
	(void)driver;
	if (text.empty() || color.getAlpha() == 0)
		return;
	gui::IGUIFont *font = getFontPx(px, bold);
	if (!font)
		return;
	core::stringw wtext(utf8_to_wide(text).c_str());
	const core::dimension2d<u32> dim = font->getDimension(wtext.c_str());
	const s32 w = (s32)dim.Width + 6;
	const s32 h = (s32)dim.Height + 6;
	const s32 off = std::max<s32>(1, (s32)px / 18);
	const u32 shadow_a = color.getAlpha() * 190 / 255;
	font->draw(wtext, core::rect<s32>(x + off, y + off, x + off + w, y + off + h),
			video::SColor(shadow_a, 0, 0, 0), false, false, nullptr);
	font->draw(wtext, core::rect<s32>(x, y, x + w, y + h), color, false, false,
			nullptr);
}

} // namespace

GUILuaCraftPauseMenu::GUILuaCraftPauseMenu(gui::IGUIEnvironment *env,
		gui::IGUIElement *parent, s32 id, IMenuManager *menumgr,
		bool simple_singleplayer, const std::string &mode_text,
		const std::vector<std::string> &info_lines,
		std::function<void()> on_close) :
	GUIModalMenu(env, parent, id, menumgr, false),
	m_on_close(std::move(on_close)),
	m_mode_text(mode_text),
	m_info_lines(info_lines),
	m_open_ms(porting::getTimeMs())
{
	m_items.push_back({"continue", strgettext("Continue"), true});
	if (!simple_singleplayer)
		m_items.push_back({"password", strgettext("Change Password"), false});
	m_items.push_back({"settings", strgettext("Settings"), false});
	m_items.push_back({"exit_menu", strgettext("Exit to Menu"), false});
	m_items.push_back({"exit_os", strgettext("Exit to OS"), false});
}

GUILuaCraftPauseMenu::~GUILuaCraftPauseMenu()
{
	if (m_on_close)
		m_on_close();
}

void GUILuaCraftPauseMenu::regenerateGui(v2u32 screensize)
{
	// Cover the whole screen so that Irrlicht hit-testing (used to route touch
	// and mouse input) finds this menu and not the game below it.
	DesiredRect = core::rect<s32>(0, 0, (s32)screensize.X, (s32)screensize.Y);
	recalculateAbsolutePosition(false);
}

void GUILuaCraftPauseMenu::handleItem(const std::string &id)
{
	if (id == "continue") {
		quitMenu();
		return;
	}
	if (id == "password") {
		if (g_gamecallback)
			g_gamecallback->changePassword();
		return;
	}
	if (id == "settings") {
		if (g_gamecallback)
			g_gamecallback->openSettings();
		return;
	}
	if (id == "exit_menu") {
		if (g_gamecallback)
			g_gamecallback->disconnect();
		quitMenu();
		return;
	}
	if (id == "exit_os") {
		if (g_gamecallback)
			g_gamecallback->exitToOS();
		quitMenu();
		return;
	}
}

void GUILuaCraftPauseMenu::drawMenu()
{
	video::IVideoDriver *driver = Environment->getVideoDriver();
	if (!driver)
		return;
	const v2u32 size = driver->getScreenSize();
	const s32 W = (s32)size.X, H = (s32)size.Y;
	const f32 u = std::min((f32)W / 18.4f, (f32)H / 10.3f);
	const s32 oy = (s32)std::max(0.0f, ((f32)H - 10.3f * u) * 0.5f);
	const u64 now = porting::getTimeMs();
	const u64 elapsed = (now >= m_open_ms) ? (now - m_open_ms) : 0;
	const f32 fade_in = std::clamp((f32)elapsed / 200.0f, 0.0f, 1.0f);

	// Transparent dark gradient: very dark under the text on the left
	// (alpha 228), still dark but lighter on the empty right side (alpha 118).
	const int bands = 32;
	for (int i = 0; i < bands; i++) {
		const s32 x0 = W * i / bands;
		const s32 x1 = W * (i + 1) / bands;
		const f32 t = ((f32)i + 0.5f) / (f32)bands;
		const f32 s = t * t * (3.0f - 2.0f * t);
		const f32 a = (228.0f + (118.0f - 228.0f) * s) * fade_in;
		driver->draw2DRectangle(video::SColor((u32)std::round(a), 0, 0, 0),
				core::rect<s32>(x0, 0, x1, H));
	}

	const s32 tx = (s32)(0.86f * u);
	const s32 oyf = oy;
	const u32 header_a = (u32)std::round(255.0f * fade_in);
	drawString(driver, "LUACRAFT", tx, oyf + (s32)(1.16f * u),
			fontPx(u, 0.78f), true, video::SColor(header_a, 154, 154, 154));
	drawString(driver, strgettext("Game paused"), tx - (s32)(0.04f * u),
			oyf + (s32)(1.52f * u), fontPx(u, 2.12f), true,
			video::SColor(header_a, 255, 255, 255));
	drawString(driver, m_mode_text, tx, oyf + (s32)(2.56f * u),
			fontPx(u, 0.96f), false, video::SColor(header_a, 164, 164, 164));
	// Server / world / account information under the mode line.
	const f32 info_step = 0.40f;
	for (size_t i = 0; i < m_info_lines.size(); i++) {
		drawString(driver, m_info_lines[i], tx,
				oyf + (s32)((2.96f + (f32)i * info_step) * u),
				fontPx(u, 0.80f), false,
				video::SColor(header_a, 176, 176, 176));
	}
	const f32 div_y = 3.08f +
			(f32)m_info_lines.size() * info_step +
			(m_info_lines.empty() ? 0.0f : 0.06f);
	driver->draw2DRectangle(video::SColor((u32)std::round(190.0f * fade_in), 30, 30, 30),
			core::rect<s32>(tx, oyf + (s32)(div_y * u),
				(s32)(4.70f * u), oyf + (s32)(div_y * u) + 1));

	// Text actions on the left, staggered slide-in animation.
	m_item_rects.assign(m_items.size(), core::rect<s32>());
	const f32 first_y = (div_y + 0.42f) * u;
	const f32 avail = std::max(0.5f * u, 9.02f * u - first_y);
	const f32 step = std::min(1.16f * u,
			avail / (f32)std::max<int>(1, (int)m_items.size() - 1));
	const s32 bar_w = std::max<s32>(3, (s32)(0.06f * u));
	for (size_t i = 0; i < m_items.size(); i++) {
		const Item &item = m_items[i];
		const u64 delay = (u64)i * 55;
		const u64 it = (elapsed > delay) ? (elapsed - delay) : 0;
		const f32 t = std::clamp((f32)it / 320.0f, 0.0f, 1.0f);
		const f32 e = 1.0f - (1.0f - t) * (1.0f - t) * (1.0f - t);
		const s32 dx = -(s32)std::round((1.0f - e) * 1.05f * u);
		const u32 alpha = (u32)std::round(255.0f * e);
		const bool hovered = (item.id == m_hovered) ||
				(item.id == m_pressed) || ((int)i == m_gp_index);
		const s32 y = oyf + (s32)(first_y + (f32)i * step);
		const s32 x = tx + dx;

		const unsigned int item_px = fontPx(u, 1.56f);
		const unsigned int w = textWidth(item.label, item_px, true);
		core::rect<s32> hit((s32)(0.50f * u), y - (s32)(0.06f * u),
				x + (s32)w + (s32)(0.45f * u), y + (s32)(0.86f * u));
		m_item_rects[i] = hit;

		if (hovered || item.primary) {
			driver->draw2DRectangle(video::SColor(alpha, 255, 255, 255),
					core::rect<s32>((s32)(0.54f * u) + dx,
						y + (s32)(0.10f * u),
						(s32)(0.54f * u) + dx + bar_w,
						y + (s32)(0.66f * u) + (s32)(0.06f * u)));
		}
		video::SColor color = (hovered || item.primary) ?
				video::SColor(alpha, 255, 255, 255) :
				video::SColor(alpha, 170, 170, 170);
		drawString(driver, item.label, x, y, item_px, true, color);
	}

	drawString(driver, "LuaCraft  -  Luanti 5.18.1",
			tx, oyf + (s32)(9.56f * u), fontPx(u, 0.68f), false,
			video::SColor((u32)std::round(160.0f * fade_in), 118, 118, 118));
}

bool GUILuaCraftPauseMenu::OnEvent(const SEvent &event)
{
	if (event.EventType == EET_GAMEPAD_BUTTON_EVENT &&
			event.GamepadButtonEvent.PressedDown && !m_items.empty()) {
		const GamepadButton b = event.GamepadButtonEvent.Button;
		const int n = (int)m_items.size();
		m_gp_index = std::clamp(m_gp_index, 0, n - 1);
		if (b == GamepadButton::DPAD_UP) {
			m_gp_index = (m_gp_index - 1 + n) % n;
			m_hovered.clear();
			return true;
		}
		if (b == GamepadButton::DPAD_DOWN) {
			m_gp_index = (m_gp_index + 1) % n;
			m_hovered.clear();
			return true;
		}
		if (b == GamepadButton::SOUTH) {
			handleItem(m_items[m_gp_index].id);
			return true;
		}
		if (b == GamepadButton::EAST || b == GamepadButton::START) {
			quitMenu();
			return true;
		}
		return true;
	}
	if (event.EventType == EET_KEY_INPUT_EVENT) {
		if (event.KeyInput.PressedDown && event.KeyInput.Key == KEY_ESCAPE) {
			quitMenu();
			return true;
		}
		return false;
	}
	if (event.EventType == EET_MOUSE_INPUT_EVENT) {
		const s32 x = event.MouseInput.X;
		const s32 y = event.MouseInput.Y;
		const core::position2d<s32> pos(x, y);
		if (event.MouseInput.Event == EMIE_LMOUSE_PRESSED_DOWN) {
			m_pointer = pos;
			m_pressed.clear();
			for (size_t i = 0; i < m_item_rects.size() && i < m_items.size(); i++) {
				if (m_item_rects[i].getWidth() > 0 &&
						m_item_rects[i].isPointInside(pos)) {
					m_pressed = m_items[i].id;
					m_gp_index = (int)i;
					break;
				}
			}
			return true;
		}
		if (event.MouseInput.Event == EMIE_MOUSE_MOVED) {
			m_pointer = pos;
			m_hovered.clear();
			for (size_t i = 0; i < m_item_rects.size() && i < m_items.size(); i++) {
				if (m_item_rects[i].getWidth() > 0 &&
						m_item_rects[i].isPointInside(pos)) {
					m_hovered = m_items[i].id;
					m_gp_index = (int)i;
					break;
				}
			}
			return true;
		}
		if (event.MouseInput.Event == EMIE_LMOUSE_LEFT_UP) {
			m_pointer = pos;
			const std::string pressed = m_pressed;
			m_pressed.clear();
			if (!pressed.empty()) {
				for (size_t i = 0; i < m_item_rects.size() && i < m_items.size(); i++) {
					if (m_items[i].id == pressed &&
							m_item_rects[i].isPointInside(pos)) {
						handleItem(pressed);
						break;
					}
				}
			}
			return true;
		}
	}
	return Parent ? Parent->OnEvent(event) : false;
}
