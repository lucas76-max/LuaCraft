// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Native monochrome main menu prototype, drawn in C++ with the video driver.
// It is shown on top of the Lua main menu (which keeps running for data and
// actions) and can hand back to the classic formspec menu temporarily.

#pragma once

#include "modalMenu.h"

#include <functional>
#include <string>
#include <vector>

namespace video {
class ITexture;
class IVideoDriver;
}

class GUILuantiPlusMenu : public GUIModalMenu
{
public:
	GUILuantiPlusMenu(gui::IGUIEnvironment *env, gui::IGUIElement *parent, s32 id,
			IMenuManager *menumgr, std::function<void()> on_close = {});

	void regenerateGui(v2u32 screensize) override;
	void drawMenu() override;
	bool OnEvent(const SEvent &event) override;

protected:
	std::wstring getLabelByID(s32 id) override { return L""; }
	std::string getNameByID(s32 id) override { return ""; }

private:
	struct Layout {
		v2u32 screensize{0, 0};
		f32 u = 1.0f;
		s32 ox = 0;
		s32 oy = 0;
		std::vector<core::rect<s32>> titles;
		core::rect<s32> settings;
		core::rect<s32> classic;
		core::rect<s32> content;
	};

	Layout m_layout;
	std::function<void()> m_on_close;

	int m_section = 0;
	u64 m_start_ms = 0;
	u64 m_fade_start_ms = 0;

	u32 m_bg_index = 0;
	std::string m_bg_name;
	video::ITexture *m_bg_tex = nullptr;
	video::ITexture *m_logo_tex = nullptr;
	video::ITexture *m_card_tex = nullptr;
	video::ITexture *m_btn_ghost = nullptr;
	video::ITexture *m_btn_ghost_hover = nullptr;
	video::ITexture *m_btn_ghost_pressed = nullptr;
	video::ITexture *m_btn_primary = nullptr;
	video::ITexture *m_btn_primary_hover = nullptr;
	video::ITexture *m_btn_primary_pressed = nullptr;
	bool m_assets_loaded = false;

	void computeLayout(v2u32 screensize);
	void loadAssets(video::IVideoDriver *driver);
	void refreshBackground(video::IVideoDriver *driver);
	video::ITexture *packTexture(video::IVideoDriver *driver, const char *name);

	void switchSection(int section);
	void closeNativeMenu();

	void drawBackground(video::IVideoDriver *driver, u64 now);
	void drawChrome(video::IVideoDriver *driver, u64 now);
	void drawContent(video::IVideoDriver *driver, u64 now);
	void drawFade(video::IVideoDriver *driver, u64 now);
};
