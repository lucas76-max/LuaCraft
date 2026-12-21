// Luanti
// SPDX-License-Identifier: LGPL-2.1-or-later
// Copyright (C) 2013 sapier
// Copyright (C) 2025 grorp

#pragma once

#include "l_base.h"

class ModApiMenuCommon: public ModApiBase
{
private:
	static int l_gettext(lua_State *L);
	static int l_get_active_driver(lua_State *L);
	static int l_driver_supports_shadows(lua_State *L);
	static int l_irrlicht_device_supports_touch(lua_State *L);
	static int l_normalize_keycode(lua_State *L);
	static int l_get_key_description(lua_State *L);
	static int l_reload_language(lua_State *L);
	static int l_lp_vault_set(lua_State *L);
	static int l_lp_vault_get(lua_State *L);
	static int l_lp_vault_delete(lua_State *L);

public:
	static void Initialize(lua_State *L, int top);
	static void InitializeAsync(lua_State *L, int top);
};
