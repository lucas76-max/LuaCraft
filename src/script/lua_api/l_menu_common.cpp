// Luanti
// SPDX-License-Identifier: LGPL-2.1-or-later
// Copyright (C) 2013 sapier
// Copyright (C) 2025 grorp

#include "l_menu_common.h"

#include "client/renderingengine.h"
#include "client/shadows/dynamicshadowsrender.h"
#include "gettext.h"
#include "lua_api/l_internal.h"
#include "porting.h"
#ifdef __ANDROID__
#include "porting_android.h"
#endif
#include <cstdlib>


int ModApiMenuCommon::l_gettext(lua_State *L)
{
	const char *srctext = luaL_checkstring(L, 1);
	const char *text = *srctext ? gettext(srctext) : "";
	lua_pushstring(L, text);

	return 1;
}


int ModApiMenuCommon::l_get_active_driver(lua_State *L)
{
	auto drivertype = RenderingEngine::get_video_driver()->getDriverType();
	lua_pushstring(L, RenderingEngine::getVideoDriverInfo(drivertype).name.c_str());
	return 1;
}


int ModApiMenuCommon::l_driver_supports_shadows(lua_State *L)
{
	auto *device = RenderingEngine::get_raw_device();
	lua_pushboolean(L, ShadowRenderer::isSupported(device->getVideoDriver()));
	return 1;
}


int ModApiMenuCommon::l_irrlicht_device_supports_touch(lua_State *L)
{
	lua_pushboolean(L, RenderingEngine::get_raw_device()->supportsTouchEvents());
	return 1;
}


int ModApiMenuCommon::l_normalize_keycode(lua_State *L)
{
	auto keystr = luaL_checkstring(L, 1);
	lua_pushstring(L, KeyPress(keystr).sym().c_str());
	return 1;
}


int ModApiMenuCommon::l_get_key_description(lua_State *L)
{
	const char *keystr = luaL_checkstring(L, 1);
	KeyPress kp(keystr);
	std::string name = kp.name();
	lua_pushstring(L, name.c_str());
	return 1;
}


// LuaCraft: apply a new language immediately (empty string = system language).
int ModApiMenuCommon::l_reload_language(lua_State *L)
{
	const char *lang = luaL_optstring(L, 1, "");
#ifdef __ANDROID__
	if (!lang || !*lang) {
		// Fall back to the system language stored in LANG by porting_android.
		unsetenv("LANGUAGE");
		init_gettext(porting::path_locale.c_str(), "", 0, nullptr);
		lua_pushboolean(L, true);
		return 1;
	}
#endif
	init_gettext(porting::path_locale.c_str(), lang ? lang : "", 0, nullptr);
	lua_pushboolean(L, true);
	return 1;
}


// LuaCraft: encrypted local vault for saved server logins.
int ModApiMenuCommon::l_lp_vault_set(lua_State *L)
{
	const char *name = luaL_checkstring(L, 1);
	size_t len = 0;
	const char *value = luaL_checklstring(L, 2, &len);
	bool ok = false;
#ifdef __ANDROID__
	ok = porting::vaultSet(name, std::string(value, len));
#else
	(void)len;
#endif
	lua_pushboolean(L, ok);
	return 1;
}

int ModApiMenuCommon::l_lp_vault_get(lua_State *L)
{
	const char *name = luaL_checkstring(L, 1);
	std::string value;
#ifdef __ANDROID__
	if (porting::vaultGet(name, value)) {
		lua_pushlstring(L, value.data(), value.size());
		return 1;
	}
#endif
	lua_pushnil(L);
	return 1;
}

int ModApiMenuCommon::l_lp_vault_delete(lua_State *L)
{
	const char *name = luaL_checkstring(L, 1);
#ifdef __ANDROID__
	porting::vaultDelete(name);
#endif
	lua_pushboolean(L, true);
	return 1;
}


void ModApiMenuCommon::Initialize(lua_State *L, int top)
{
	API_FCT(gettext);
	API_FCT(reload_language);
	API_FCT(lp_vault_set);
	API_FCT(lp_vault_get);
	API_FCT(lp_vault_delete);
	API_FCT(get_active_driver);
	API_FCT(driver_supports_shadows);
	API_FCT(irrlicht_device_supports_touch);
	API_FCT(normalize_keycode);
	API_FCT(get_key_description);
}


void ModApiMenuCommon::InitializeAsync(lua_State *L, int top)
{
	API_FCT(gettext);
}
