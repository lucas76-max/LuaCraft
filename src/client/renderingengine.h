// Luanti
// SPDX-License-Identifier: LGPL-2.1-or-later
// Copyright (C) 2010-2013 celeron55, Perttu Ahola <celeron55@gmail.com>
// Copyright (C) 2017 nerzhul, Loic Blot <loic.blot@unix-experience.fr>

#pragma once

#include <deque>
#include <vector>
#include <memory>
#include <string>
#include "client/inputhandler.h"
#include "debug.h"
#include "config.h"
#include "client/shader.h"
#include "client/render/core.h"
// include the shadow mapper classes too
#include "client/shadows/dynamicshadowsrender.h"
#include <IVideoDriver.h>

#if !IS_CLIENT_BUILD
#error Do not include in server builds
#endif

struct VideoDriverInfo {
	std::string name;
	std::string friendly_name;
};

class ITextureSource;
class Client;
class Hud;

class RenderingCore;

// Instead of a mechanism to disable fog we just set it to be really far away
#define FOG_RANGE_ALL (100000 * BS)

/* Helpers */

struct FpsControl {
	FpsControl() : last_time(0), busy_time(0), sleep_time(0) {}

	void reset();

	void limit(IrrlichtDevice *device, f32 *dtime);

	u32 getBusyMs() const { return busy_time / 1000; }

	// all values in microseconds (us)
	u64 last_time, busy_time, sleep_time;
};

// Populates fogColor, fogDistance, fogShadingParameter with values from Irrlicht
class FogShaderUniformSetterFactory : public IShaderUniformSetterFactory
{
public:
	FogShaderUniformSetterFactory() {};
	virtual IShaderUniformSetter *create(const std::string &name);
};

/* Rendering engine class */

class RenderingEngine
{
public:
	RenderingEngine(MyEventReceiver *eventReceiver);
	~RenderingEngine();

	void setResizable(bool resize);

	video::IVideoDriver *getVideoDriver() { return driver; }

	static const VideoDriverInfo &getVideoDriverInfo(video::E_DRIVER_TYPE type);
	static float getDisplayDensity();

	// Show error message box to user. Intended for situations where graphics
	// output might not even be working.
	// Will block.
	static void showErrorMessageBox(const std::string &message);

	bool setupTopLevelWindow();
	bool setWindowIcon();
	void cleanupMeshCache();

	/**
	 * This takes 3d_mode into account - side-by-side will return a
	 * halved horizontal size.
	 *
	 * @return "window" size
	 */
	static v2u32 getWindowSize()
	{
		sanity_check(s_singleton);
		return s_singleton->_getWindowSize();
	}

	io::IFileSystem *get_filesystem()
	{
		return m_device->getFileSystem();
	}

	static video::IVideoDriver *get_video_driver()
	{
		sanity_check(s_singleton && s_singleton->m_device);
		return s_singleton->m_device->getVideoDriver();
	}

	scene::ISceneManager *get_scene_manager()
	{
		return m_device->getSceneManager();
	}

	static IrrlichtDevice *get_raw_device()
	{
		sanity_check(s_singleton && s_singleton->m_device);
		return s_singleton->m_device;
	}

	gui::IGUIEnvironment *get_gui_env()
	{
		return m_device->getGUIEnvironment();
	}

	// If "indef_pos" is given, the value of "percent" is ignored and an indefinite
	// progress bar is drawn.
	// `stage` is an optional stable key for the current loading step (for
	// example "media"). When null it is derived from `percent`.
	// `stage_bytes_done`/`stage_bytes_remaining` are optional byte progress
	// values for steps measured in bytes (media download).
	void draw_load_screen(const std::wstring &text,
			gui::IGUIEnvironment *guienv, ITextureSource *tsrc,
			float dtime = 0, int percent = 0, float *indef_pos = nullptr,
			const std::wstring &bottom_text = {},
			const char *stage = nullptr, u64 stage_bytes_done = 0,
			u64 stage_bytes_remaining = 0);

	void draw_scene(video::SColor skycolor, bool show_hud,
			bool draw_wield_tool, bool draw_crosshair);

	void initialize(Client *client, Hud *hud);
	void finalize();

	bool run()
	{
		return m_device->run();
	}

	// FIXME: this is still global when it shouldn't be
	static ShadowRenderer *get_shadow_renderer()
	{
		if (s_singleton && s_singleton->core)
			return s_singleton->core->get_shadow_renderer();
		return nullptr;
	}
	static std::vector<video::E_DRIVER_TYPE> getSupportedVideoDrivers();

	static void autosaveScreensizeAndCo(
			const core::dimension2d<u32> initial_screen_size,
			const bool initial_window_maximized);

	static PointerType getLastPointerType()
	{
		sanity_check(s_singleton && s_singleton->m_receiver);
		return s_singleton->m_receiver->getLastPointerType();
	}

	video::SColor m_menu_sky_color = video::SColor(255, 140, 186, 250);
	video::SColor m_menu_clouds_color = video::SColor(255, 240, 240, 255);

private:
	static void settingChangedCallback(const std::string &name, void *data);
	v2u32 _getWindowSize() const;

	std::unique_ptr<RenderingCore> core;
	IrrlichtDevice *m_device = nullptr;
	video::IVideoDriver *driver;
	MyEventReceiver *m_receiver = nullptr;
	static RenderingEngine *s_singleton;

	// LuaCraft: loading screen state (menu screenshot, zoom loop, progress)
	video::ITexture *m_load_bg_texture = nullptr;
	video::ITexture *m_load_logo_texture = nullptr;
	std::string m_load_bg_name;
	float m_load_bg_phase = 0.0f;
	float m_load_screen_time = 0.0f;
	float m_load_shown_percent = 0.0f;
	int m_load_bg_index = -1;
	int m_load_bg_actual = -1;
	u64 m_load_session_last_ms = 0;
	u64 m_load_session_start_ms = 0;
	u64 m_load_bg_last_switch_ms = 0;
	bool m_load_session_active = false;
	bool m_load_session_done = false;

	// LuaCraft: per-stage remaining time estimate.
	struct LoadSample {
		u64 ms = 0;
		float progress = 0.0f;
		u64 bytes = 0;
	};
	bool m_load_eta_valid = false;
	double m_load_eta_deadline_ms = 0.0;
	float m_load_eta_display_secs = 0.0f;
	u64 m_load_eta_shown_ms = 0;
	std::string m_load_stage;
	u64 m_load_stage_start_ms = 0;
	u64 m_load_stage_last_progress_ms = 0;
	float m_load_stage_progress = 0.0f;
	float m_load_stage_rate = 0.0f; // fraction/s or bytes/s, per stage
	bool m_load_stage_has_rate = false;
	u64 m_load_stage_last_rate_ms = 0;
	u64 m_load_stage_last_bytes = 0;
	std::deque<LoadSample> m_load_samples;
};
