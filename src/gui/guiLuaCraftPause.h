// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Simple native pause menu: text actions on the left, dark gradient over the
// paused game (very dark under the text, lighter on the right), slide-in
// animation on open. No cards, no background image, no extra information.

#pragma once

#include "modalMenu.h"

#include <functional>
#include <string>
#include <vector>

class GUILuaCraftPauseMenu : public GUIModalMenu
{
public:
	GUILuaCraftPauseMenu(gui::IGUIEnvironment *env, gui::IGUIElement *parent,
			s32 id, IMenuManager *menumgr, bool simple_singleplayer,
			const std::string &mode_text,
			const std::vector<std::string> &info_lines,
			std::function<void()> on_close);
	~GUILuaCraftPauseMenu() override;

	void regenerateGui(v2u32 screensize) override;
	void drawMenu() override;
	bool OnEvent(const SEvent &event) override;
	bool pausesGame() override { return true; }

protected:
	std::wstring getLabelByID(s32 id) override { return L""; }
	std::string getNameByID(s32 id) override { return ""; }

private:
	struct Item {
		std::string id;
		std::string label;
		bool primary = false;
	};

	void handleItem(const std::string &id);

	std::vector<Item> m_items;
	std::vector<core::rect<s32>> m_item_rects;
	std::function<void()> m_on_close;
	std::string m_mode_text;
	std::vector<std::string> m_info_lines;
	int m_gp_index = 0;
	u64 m_open_ms = 0;
	v2s32 m_pointer;
	std::string m_pressed;
	std::string m_hovered;
};
