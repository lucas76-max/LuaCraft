// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Native monochrome main menu, drawn in C++ with the video driver.
// It is shown on top of the Lua main menu (which keeps running for data and
// actions) and talks to it through a small Lua bridge (luacraft_call).
// The classic formspec menu stays available as a fallback.

#pragma once

#include "modalMenu.h"

#include <functional>
#include <map>
#include <string>
#include <utility>
#include <vector>

namespace video {
class ITexture;
class IVideoDriver;
}

class GUILuantiPlusMenu : public GUIModalMenu
{
public:
	using LuaCall = std::function<std::string(const std::string &, const std::string &)>;

	GUILuantiPlusMenu(gui::IGUIEnvironment *env, gui::IGUIElement *parent, s32 id,
			IMenuManager *menumgr, std::function<void()> on_close = {},
			LuaCall lua_call = {});

	void regenerateGui(v2u32 screensize) override;
	void drawMenu() override;
	/// Called by GUIEngine when a classic Lua dialog shown above the menu
	/// (settings, ContentDB...) has closed: refresh data and re-hook Lua state.
	void onDialogClosed();
	bool OnEvent(const SEvent &event) override;
#ifdef __ANDROID__
	void getAndroidUIInput() override;
#endif

protected:
	std::wstring getLabelByID(s32 id) override { return L""; }
	std::string getNameByID(s32 id) override { return ""; }

private:
	enum class Field {
		None = 0,
		Name,
		Address,
		Port,
		Password,
		Search,
		NewWorldName,
		Count
	};

	enum class Confirm {
		None = 0,
		DeleteWorld,
		UninstallPkg
	};

	struct Button {
		std::string id;
		std::string label;
		bool primary = false;
		bool small = false;
		core::rect<s32> rect;
	};

	struct Layout {
		v2u32 screensize{0, 0};
		f32 u = 1.0f;
		s32 ox = 0;
		s32 oy = 0;
		std::vector<core::rect<s32>> titles;
		core::rect<s32> settings;
		core::rect<s32> classic;
		core::rect<s32> content;
		core::rect<s32> list;
		core::rect<s32> details;
		core::rect<s32> field_label[(int)Field::Count];
		core::rect<s32> field_box[(int)Field::Count];
		std::vector<Button> buttons;
		core::rect<s32> overlay;
		core::rect<s32> overlay_sub; // extra row inside the overlay
		s32 notice_y = 0;
	};

	struct ServerEntry {
		std::string name, address, description;
		int port = 30000;
		int players = 0, max_players = 0, ping = -1;
		bool favorite = false;
		bool compatible = true;
	};

	struct WorldEntry {
		std::string name, game, gameid;
		int index = 0;
	};

	struct PkgEntry {
		std::string name, title, description, author, path, type;
		bool enabled = false;
		bool is_modpack = false;
		int order = 0;
	};

	struct GameEntry {
		std::string id, title;
	};

	Layout m_layout;
	LuaCall m_lua;
	std::function<void()> m_on_close;

	int m_section = 0;
	u64 m_start_ms = 0;
	u64 m_fade_start_ms = 0;
	u64 m_next_poll_ms = 0;
	u64 m_content_anim_ms = 0;
	u64 m_title_anim_ms = 0;
	f32 m_title_anim_from_y = 0.0f;
	int m_prev_section = 0;

	int m_bg_index = 0;
	int m_bg_actual_index = -1;
	bool m_bg_first = true;
	bool m_bg_change_pending = false;
	int m_bg_candidate = -1;
	u64 m_bg_request_ms = 0;
	u64 m_bg_last_switch_ms = 0;
	u64 m_bg_anim_ms = 0;
	video::ITexture *m_bg_tex = nullptr;
	video::ITexture *m_bg_prev_tex = nullptr;
	video::ITexture *m_logo_tex = nullptr;
	video::ITexture *m_card_tex = nullptr;
	video::ITexture *m_card_dark = nullptr;
	video::ITexture *m_field_tex = nullptr;
	video::ITexture *m_btn_ghost = nullptr;
	video::ITexture *m_btn_ghost_hover = nullptr;
	video::ITexture *m_btn_ghost_pressed = nullptr;
	video::ITexture *m_btn_primary = nullptr;
	video::ITexture *m_btn_primary_hover = nullptr;
	video::ITexture *m_btn_primary_pressed = nullptr;
	bool m_assets_loaded = false;

	// Data for the native screens
	std::vector<ServerEntry> m_servers;
	std::vector<WorldEntry> m_worlds;
	std::vector<GameEntry> m_games;
	std::vector<PkgEntry> m_pkgs;

	int m_sel_server = -1;
	int m_sel_world = -1;
	int m_sel_pkg = -1;
	int m_pkg_kind = 0; // 0 games, 1 mods, 2 texture packs
	bool m_host = false;
	bool m_online_pending = false;
	u64 m_online_since_ms = 0;

	// Saved logins (encrypted vault, loaded through the Lua bridge).
	struct SavedAccount {
		std::string name, password;
	};
	struct SavedLoginServer {
		std::vector<SavedAccount> accounts;
		int current = 0;
	};
	bool m_remember_password = false;
	std::map<std::string, SavedLoginServer> m_saved_logins;
	static std::string savedLoginKey(const std::string &address, int port);
	void applySavedLogin(const std::string &address, int port, bool clear_if_missing);

	// Filtered view of the server list (search field).
	std::vector<int> m_server_view;
	void rebuildServerView();

	// LuaCraft in-app updater state (Android; empty elsewhere).
	bool m_update_started = false;
	u64 m_update_next_poll_ms = 0;
	std::string m_update_state = "idle";
	std::string m_update_version;
	std::string m_update_error;
	std::string m_update_url;
	int m_update_progress = 0;
	std::string updateButtonLabel() const;
	void pollUpdate(u64 now);
	bool handleGamepad(const SEvent &event, u64 now);

	float m_scroll_px = 0.0f;
	float m_row_h = 64.0f;

	// Text fields
	Field m_edit_field = Field::None;
	std::string m_field_values[(int)Field::Count];

	// Overlay (confirmation / new world)
	Confirm m_confirm = Confirm::None;
	bool m_new_world = false;
	int m_new_game_idx = 0;

	// Transient notice text
	std::string m_notice;
	u64 m_notice_until = 0;

	// LuaCraft: native Settings screen (model comes from the Lua bridge).
	struct SetPage {
		std::string id, title, section;
	};
	struct SetOpt {
		std::string label, value;
		bool active = false;
	};
	struct SetFlagOpt {
		std::string name, label;
		bool on = false;
	};
	struct SetLoginEntry {
		int idx = 0;
		std::string address, name;
		int port = 30000;
		int accounts = 1;
		bool pending = false;
	};
	struct SetItem {
		std::string kind, name, type, label, desc, value, default_text, action, text;
		int idx = 0;
		int selected = 1;
		float min = 0.0f, max = 0.0f, step = 1.0f;
		bool bool_value = false;
		bool has_value = false;
		bool primary = false;
		std::vector<SetOpt> options;
		std::vector<SetFlagOpt> possible;
		std::string intro, note, toggle_label, unavailable_text, empty_text;
		std::string confirm_text, delete_label, cancel_label;
		bool remember = false;
		bool available = false;
		std::vector<SetLoginEntry> entries;
	};
	struct SetHit {
		core::rect<s32> rect;
		int type = 0; // 0 action, 1 field edit, 2 search edit
		std::string action;
		int idx = -1;
	};
	bool m_settings_open = false;
	bool m_set_loaded = false;
	std::string m_set_page, m_set_page_title, m_set_query;
	std::vector<SetPage> m_set_pages;
	std::vector<SetItem> m_set_items;
	bool m_set_advanced = false;
	bool m_set_technical = false;
	float m_set_left_scroll = 0.0f;
	float m_set_right_scroll = 0.0f;
	float m_set_left_max = 0.0f;
	float m_set_right_max = 0.0f;
	std::vector<SetHit> m_set_hits;
	core::rect<s32> m_set_left_rect;
	core::rect<s32> m_set_content_rect;
	core::rect<s32> m_set_search_rect;
	int m_set_drag = 0; // 0 none, 1 left list, 2 right content
	bool m_set_drag_moved = false;
	s32 m_set_drag_start_y = 0;
	float m_set_drag_start_scroll = 0.0f;
	int m_set_edit_mode = 0; // 0 none, 1 search, 2 setting field
	int m_set_edit_idx = -1;
	std::string m_set_edit_value;
	void openSettings();
	void closeSettings();
	void refreshSettings(const std::string &query = std::string(), bool use_query = false);
	void settingsAction(const std::vector<std::pair<std::string, std::string>> &fields);
	void settingsActionOne(const std::string &key, const std::string &value = "true");
	void startSetEdit(int mode, int idx, const std::string &value);
	void applySetEdit(const std::string &value);
	bool handleSettingsKey(const SEvent &event);
	bool handleSettingsPress(const core::position2d<s32> &pos, u64 now);
	void drawSettings(video::IVideoDriver *driver, u64 now);
	void setButton(video::IVideoDriver *driver, const core::rect<s32> &r,
			const std::string &label, bool primary, bool hover, unsigned int px,
			const core::rect<s32> *clip = nullptr);
	void setFieldBox(video::IVideoDriver *driver, const core::rect<s32> &r,
			const std::string &text, bool editing, const core::rect<s32> *clip = nullptr,
			bool centered = false);

	// Pointer drag state for list scrolling
	bool m_drag_active = false;
	bool m_drag_moved = false;
	s32 m_drag_start_y = 0;
	s32 m_drag_last_y = 0;
	s32 m_drag_start_x = 0;
	float m_drag_start_scroll = 0.0f;

	void computeLayout(v2u32 screensize);
	void addButton(const std::string &id, const std::string &label, bool primary,
			bool small, s32 x, s32 y, s32 h, s32 *next_x = nullptr);
	void layoutActionRow(s32 start_x, s32 y, s32 h);
	void loadAssets(video::IVideoDriver *driver);
	void refreshBackground(video::IVideoDriver *driver);
	video::ITexture *packTexture(video::IVideoDriver *driver, const char *name);

	bool callLua(const std::string &func, const std::string &argjson,
			std::string *result = nullptr);
	void refreshData(bool initial = false);
	void refreshOnline(bool syncFields);
	void refreshLocal(bool initial);
	void refreshContent();
	void pollAsync(u64 now);

	void switchSection(int section);
	void closeNativeMenu();
	void showNotice(const std::string &text);
	void setFieldValue(Field field, const std::string &value, bool commit);
	void startEdit(Field field);
	void handleAction(const std::string &id, u64 now);
	void selectRow(int row, u64 now);
	void scrollToRow(int row);

	s32 listRowAt(s32 x, s32 y) const;
	int rowCount() const;
	void clampScroll(v2u32 screensize);

	void drawBackground(video::IVideoDriver *driver, u64 now);
	void drawChrome(video::IVideoDriver *driver, u64 now);
	void drawContent(video::IVideoDriver *driver, u64 now);
	void drawServerList(video::IVideoDriver *driver, u64 now);
	void drawServerDetails(video::IVideoDriver *driver, u64 now);
	void drawWorldList(video::IVideoDriver *driver, u64 now);
	void drawContentScreen(video::IVideoDriver *driver, u64 now);
	void drawField(video::IVideoDriver *driver, Field field, const std::string &label,
			const std::string &placeholder, bool password = false);
	void drawButtons(video::IVideoDriver *driver, u64 now);
	void drawOverlay(video::IVideoDriver *driver, u64 now);
	void drawFade(video::IVideoDriver *driver, u64 now);
};
