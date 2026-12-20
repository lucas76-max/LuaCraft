// Luanti
// SPDX-License-Identifier: LGPL-2.1-or-later
// Copyright (C) 2010-2013 celeron55, Perttu Ahola <celeron55@gmail.com>
// Copyright (C) 2017 nerzhul, Loic Blot <loic.blot@unix-experience.fr>

#include <optional>
#include <sstream>
#include <irrlicht.h>
#include "IMeshCache.h"
#include "fontengine.h"
#include "client.h"
#include "clouds.h"
#include "util/numeric.h"
#include "guiscalingfilter.h"
#include "localplayer.h"
#include "gettext.h"
#include "client/hud.h"
#include "client/texturesource.h"
#include "camera.h"
#include "minimap.h"
#include "porting.h"
#include "clientmap.h"
#include "renderingengine.h"
#include "render/core.h"
#include "render/factory.h"
#include "filesys.h"
#include "irrlicht_changes/static_text.h"
#include "irr_ptr.h"

RenderingEngine *RenderingEngine::s_singleton = nullptr;

/* Helper classes */

void FpsControl::reset()
{
	last_time = porting::getTimeUs();
}

void FpsControl::limit(IrrlichtDevice *device, f32 *dtime)
{
	const float fps_limit = device->isWindowFocused()
			? g_settings->getFloat("fps_max")
			: g_settings->getFloat("fps_max_unfocused");
	const u64 frametime_min = 1000000.0f / std::max(fps_limit, 1.0f);

	u64 time = porting::getTimeUs();

	if (time > last_time) // Make sure time hasn't overflowed
		busy_time = time - last_time;
	else
		busy_time = 0;

	if (busy_time < frametime_min) {
		sleep_time = frametime_min - busy_time;
		porting::preciseSleepUs(sleep_time);
	} else {
		sleep_time = 0;
	}

	// Read the timer again to accurately determine how long we actually slept,
	// rather than calculating it by adding sleep_time to time.
	time = porting::getTimeUs();

	if (time > last_time) // Make sure last_time hasn't overflowed
		*dtime = (time - last_time) / 1000000.0f;
	else
		*dtime = 0;

	last_time = time;
}

class FogShaderUniformSetter : public IShaderUniformSetter
{
	CachedPixelShaderSetting<float, 4> m_fog_color{"fogColor"};
	CachedPixelShaderSetting<float> m_fog_distance{"fogDistance"};
	CachedPixelShaderSetting<float> m_fog_shading_parameter{"fogShadingParameter"};

public:
	void onSetUniforms(video::IMaterialRendererServices *services) override
	{
		auto *driver = services->getVideoDriver();
		assert(driver);

		video::SColor fog_color;
		video::E_FOG_TYPE fog_type = video::EFT_FOG_LINEAR;
		f32 fog_start = 0;
		f32 fog_end = 0;
		f32 fog_density = 0;
		bool fog_pixelfog = false;
		bool fog_rangefog = false;
		driver->getFog(fog_color, fog_type, fog_start, fog_end, fog_density,
				fog_pixelfog, fog_rangefog);

		video::SColorf fog_colorf(fog_color);
		m_fog_color.set(fog_colorf, services);

		m_fog_distance.set(&fog_end, services);

		float parameter = 0;
		if (fog_end > 0)
			parameter = 1.0f / (1.0f - fog_start / fog_end);
		m_fog_shading_parameter.set(&parameter, services);
	}
};

IShaderUniformSetter *FogShaderUniformSetterFactory::create(const std::string &name)
{
	return new FogShaderUniformSetter();
}

/* Other helpers */

static std::optional<video::E_DRIVER_TYPE> chooseVideoDriver()
{
	auto &&configured_name = g_settings->get("video_driver");
	if (configured_name.empty())
		return std::nullopt;

	auto &&drivers = RenderingEngine::getSupportedVideoDrivers();
	for (auto driver: drivers) {
		auto &&info = RenderingEngine::getVideoDriverInfo(driver);
		if (!strcasecmp(configured_name.c_str(), info.name.c_str()))
			return driver;
	}

	errorstream << "Invalid video_driver specified: " << configured_name << std::endl;
	return std::nullopt;
}

static inline auto getVideoDriverName(video::E_DRIVER_TYPE driver)
{
	return RenderingEngine::getVideoDriverInfo(driver).friendly_name;
}

static IrrlichtDevice *createDevice(SIrrlichtCreationParameters params, std::optional<video::E_DRIVER_TYPE> requested_driver)
{
	if (requested_driver) {
		params.DriverType = *requested_driver;
		infostream << "Trying video driver " << getVideoDriverName(params.DriverType) << std::endl;
		if (auto *device = createDeviceEx(params))
			return device;
		errorstream << "Failed to initialize the " << getVideoDriverName(params.DriverType) << " video driver" << std::endl;
	}
	sanity_check(requested_driver != video::EDT_NULL);

	// try to find any working video driver
	for (auto fallback_driver: RenderingEngine::getSupportedVideoDrivers()) {
		if (fallback_driver == video::EDT_NULL || fallback_driver == requested_driver)
			continue;
		params.DriverType = fallback_driver;
		infostream << "Trying video driver " << getVideoDriverName(params.DriverType) << std::endl;
		if (auto *device = createDeviceEx(params))
			return device;
	}

	throw BaseException(gettext("Could not initialize any supported video driver!"));
}

/* RenderingEngine class */

RenderingEngine::RenderingEngine(MyEventReceiver *receiver)
{
	sanity_check(!s_singleton);

	// Resolution selection
	bool fullscreen = g_settings->getBool("fullscreen");
#ifdef __ANDROID__
	u16 screen_w = 0, screen_h = 0;
	bool window_maximized = false;
#else
	u16 screen_w = std::max<u16>(g_settings->getU16("screen_w"), 1);
	u16 screen_h = std::max<u16>(g_settings->getU16("screen_h"), 1);
	// If I…
	// 1. … set fullscreen = true and window_maximized = true on startup
	// 2. … set fullscreen = false later
	// on Linux with SDL, everything breaks.
	// => Don't do it.
	bool window_maximized = !fullscreen && g_settings->getBool("window_maximized");
#endif

	// bpp, fsaa, vsync
	bool vsync = g_settings->getBool("vsync");
	// Don't enable MSAA in OpenGL context creation if post-processing is enabled,
	// the post-processing pipeline handles it.
	bool enable_fsaa = g_settings->get("antialiasing") == "fsaa" &&
			!g_settings->getBool("enable_post_processing");
	u16 fsaa = enable_fsaa ? MYMAX(2, g_settings->getU16("fsaa")) : 0;

	// Determine driver
	auto driverType = chooseVideoDriver();

	SIrrlichtCreationParameters params = SIrrlichtCreationParameters();
	if (tracestream)
		params.LoggingLevel = ELL_DEBUG;
	params.WindowSize = core::dimension2d<u32>(screen_w, screen_h);
	params.AntiAlias = fsaa;
	params.Fullscreen = fullscreen;
	params.WindowMaximized = window_maximized;
	params.WindowResizable = 1; // 1 means always (required for window_maximized)
	params.Stencilbuffer = false;
	params.Vsync = vsync;
	params.EventReceiver = receiver;
	params.DriverDebug = g_settings->getBool("opengl_debug");

	// there is no standardized path for these on desktop
	std::string rel_path = std::string("client") + DIR_DELIM
			+ "shaders" + DIR_DELIM + "Irrlicht";
	params.OGLES2ShaderPath = (porting::path_share + DIR_DELIM + rel_path + DIR_DELIM).c_str();

	m_device = createDevice(params, driverType);
	driver = m_device->getVideoDriver();
	verbosestream << "Using the " << getVideoDriverName(driver->getDriverType()) << " video driver" << std::endl;

	// This changes the minimum allowed number of vertices in a VBO. Default is 500.
	driver->setMinHardwareBufferVertexCount(4);

	m_receiver = receiver;

	s_singleton = this;

	g_settings->registerChangedCallback("fullscreen", settingChangedCallback, this);
	g_settings->registerChangedCallback("window_maximized", settingChangedCallback, this);
}

RenderingEngine::~RenderingEngine()
{
	sanity_check(s_singleton == this);

	g_settings->deregisterAllChangedCallbacks(this);

	core.reset();
	m_device->closeDevice();
	m_device->drop();
	s_singleton = nullptr;
}

void RenderingEngine::settingChangedCallback(const std::string &name, void *data)
{
	IrrlichtDevice *device = static_cast<RenderingEngine*>(data)->m_device;
	if (name == "fullscreen") {
		device->setFullscreen(g_settings->getBool("fullscreen"));

	} else if (name == "window_maximized") {
		if (!device->isFullscreen()) {
			if (g_settings->getBool("window_maximized"))
				device->maximizeWindow();
			else
				device->restoreWindow();
		}
	}
}

v2u32 RenderingEngine::_getWindowSize() const
{
	if (core)
		return core->getVirtualSize();
	return m_device->getVideoDriver()->getScreenSize();
}

void RenderingEngine::setResizable(bool resize)
{
	m_device->setResizable(resize);
}

void RenderingEngine::cleanupMeshCache()
{
	auto mesh_cache = m_device->getSceneManager()->getMeshCache();
	mesh_cache->clear();
}

bool RenderingEngine::setupTopLevelWindow()
{
	return setWindowIcon();
}

bool RenderingEngine::setWindowIcon()
{
	irr_ptr<video::IImage> img(driver->createImageFromFile(
			(porting::path_share + "/textures/base/pack/logo.png").c_str()));
	if (!img) {
		warningstream << "Could not load icon file." << std::endl;
		return false;
	}

	return m_device->setWindowIcon(img.get());
}

/*
	LuaCraft: loading screen.
	Draws the current menu background screenshot with a slow zoom in/out loop,
	"LuaCraft" at the top left, the current loading step and progress at the
	bottom right, and the credit of the displayed image at the bottom left.
*/
void RenderingEngine::draw_load_screen(const std::wstring &text,
		gui::IGUIEnvironment *guienv, ITextureSource *tsrc, float dtime,
		int percent, float *indef_pos, const std::wstring &bottom_text)
{
	// Kept for signature compatibility: the screen is drawn directly with the
	// video driver and the font engine.
	(void)guienv;
	(void)tsrc;

	static const char *const bg_files[] = {
		"lp_shot_1.jpg", "lp_shot_2.jpg", "lp_shot_3.jpg",
		"lp_shot_4.jpg", "lp_shot_5.jpg", "lp_shot_6.jpg",
		"lp_shot_7.jpg", "lp_shot_8.jpg", "lp_shot_9.jpg",
		"lp_shot_10.jpg", "lp_shot_11.jpg", "lp_shot_12.jpg",
	};
	static const wchar_t *const bg_credits[] = {
		L"Perttu Ahola / Minetest developers - CC BY-SA 3.0 - Wikimedia Commons",
		L"SoylentCow - CC BY-SA 4.0 - Wikimedia Commons",
		L"AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
		L"AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
		L"Dokimi, Mantar et al. - CC BY-SA 3.0 - Wikimedia Commons",
		L"AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
		L"AirSThib - CC BY-SA 4.0 - Wikimedia Commons",
		L"Perttu Ahola, Vanessa Ezekowitz et al. - CC BY-SA 3.0 - Wikimedia Commons",
		L"Kotolegokot - CC BY-SA 3.0 - Wikimedia Commons",
		L"cisoun - CC BY-SA 4.0 - Wikimedia Commons",
		L"Nodecore mod: Aaron Suen; screenshot: PantheraLeo1359531 - CC BY-SA 3.0 - Wikimedia Commons",
		L"Minetest Team; screenshot: PantheraLeo1359531 - CC BY-SA 3.0 - Wikimedia Commons",
	};
	const u32 bg_count = sizeof(bg_files) / sizeof(bg_files[0]);

	auto *driver = get_video_driver();
	v2u32 screensize = getWindowSize();

	const u64 now_ms = porting::getTimeMs();
	const u64 prev_ms = m_load_session_last_ms;
	const bool new_session = !m_load_session_active ||
			prev_ms == 0 || (now_ms - prev_ms) > 2500;
	if (new_session) {
		m_load_session_active = true;
		m_load_session_start_ms = now_ms;
		m_load_screen_time = 0.0f;
		m_load_shown_percent = 0.0f;
		u32 seed = (u32)(now_ms ^ (now_ms >> 17) ^ ((u64)(uintptr_t)this));
		seed = seed * 2654435761u + 1u;
		m_load_bg_index = (int)((seed >> 8) % bg_count);
		m_load_bg_name.clear();
		m_load_bg_texture = nullptr;
		m_load_bg_last_switch_ms = now_ms;
	}
	const float real_dt = prev_ms ? std::clamp((float)(now_ms - prev_ms) / 1000.0f,
			0.0f, 0.25f) : 0.0f;
	m_load_session_last_ms = now_ms;

	// Change the background every 6 seconds during loading, never the same twice.
	if (now_ms - m_load_bg_last_switch_ms > 6000) {
		static u32 rng = 0;
		rng = rng * 1664525u + 1013904223u + (u32)(now_ms >> 3);
		int idx = (m_load_bg_index + 1 + (int)(rng % (bg_count - 1))) % (int)bg_count;
		if (idx == m_load_bg_index)
			idx = (idx + 1) % (int)bg_count;
		m_load_bg_index = idx;
		m_load_bg_name.clear();
		m_load_bg_texture = nullptr;
		m_load_bg_last_switch_ms = now_ms;
	}
	const u32 bg_index = (m_load_bg_index >= 0 && (u32)m_load_bg_index < bg_count) ?
			(u32)m_load_bg_index : 0;

	// Load (and cache) the background image for this index.
	if (m_load_bg_name != bg_files[bg_index]) {
		m_load_bg_name = bg_files[bg_index];
		m_load_bg_texture = nullptr;
		std::string path = porting::path_share + DIR_DELIM + "textures" +
				DIR_DELIM + "base" + DIR_DELIM + "pack" + DIR_DELIM +
				m_load_bg_name;
		m_load_bg_texture = driver->getTexture(path.c_str());
		if (!m_load_bg_texture)
			warningstream << "Loading screen: could not load " << path << std::endl;
	}

	// Zoom loop driven by real time (24 s period: slow zoom in, then out).
	m_load_bg_phase = (float)(now_ms - m_load_session_start_ms) / 1000.0f;
	if (m_load_bg_phase > 240.0f || m_load_bg_phase < 0.0f)
		m_load_bg_phase = 0.0f;
	const float period = 24.0f;
	const float zoom = 1.12f + 0.12f *
			(0.5f - 0.5f * cosf(2.0f * 3.14159265f * m_load_bg_phase / period));

	driver->setFog(m_menu_sky_color);
	driver->beginScene(true, true, video::SColor(255, 5, 5, 5));

	if (m_load_bg_texture) {
		const core::dimension2d<u32> srcsize =
				m_load_bg_texture->getOriginalSize();
		// Crop the source to the screen aspect ratio ("cover"), then zoom in
		// around the centre.
		const float screen_ratio =
				(float)screensize.X / (float)MYMAX(screensize.Y, 1);
		const float image_ratio =
				(float)srcsize.Width / (float)MYMAX(srcsize.Height, 1);
		float crop_w, crop_h;
		if (image_ratio > screen_ratio) {
			crop_h = (float)srcsize.Height;
			crop_w = crop_h * screen_ratio;
		} else {
			crop_w = (float)srcsize.Width;
			crop_h = crop_w / screen_ratio;
		}
		const float half_w = crop_w / zoom * 0.5f;
		const float half_h = crop_h / zoom * 0.5f;
		const float cx = srcsize.Width * 0.5f;
		const float cy = srcsize.Height * 0.5f;
		core::rect<s32> srcrect(
				(s32)(cx - half_w), (s32)(cy - half_h),
				(s32)(cx + half_w), (s32)(cy + half_h));
		core::rect<s32> destrect(0, 0,
				(s32)screensize.X, (s32)screensize.Y);
		draw2DImageFilterScaled(driver, m_load_bg_texture, destrect, srcrect,
				nullptr, nullptr, true);
	}

	// Progress value: smooth, never decreasing, and mapped so the bar reaches
	// 100% before the game is ready (some loading steps report low values).
	int target_percent = percent;
	if (indef_pos) {
		*indef_pos = fmodf(*indef_pos + (real_dt * 50.0f), 140.0f);
		target_percent = std::min((int)*indef_pos, 100);
	}
	target_percent = rangelim(target_percent, 0, 100);
	m_load_screen_time += real_dt;
	const float visual = (target_percent >= 100) ? 100.0f :
			std::min(100.0f, (float)target_percent * 1.15f + 10.0f);
	if (visual > m_load_shown_percent) {
		const float k = std::clamp(real_dt * 9.0f, 0.0f, 1.0f);
		m_load_shown_percent += (visual - m_load_shown_percent) * k;
	}
	m_load_shown_percent = rangelim(m_load_shown_percent, 0.0f, 100.0f);
	const int shown_percent = rangelim((int)std::lround(m_load_shown_percent), 0, 100);

	std::wstring step = text;
	while (!step.empty() && (step.back() == L'.' || step.back() == L' '))
		step.pop_back();
	// Some callers already append a percentage ("... 56%..."); drop it since
	// the percentage is shown separately here.
	if (!step.empty() && step.back() == L'%') {
		auto pos = step.find_last_of(L' ');
		if (pos != std::wstring::npos)
			step.erase(pos);
	}
	std::wostringstream status;
	if (!step.empty())
		status << step << L" - ";
	status << shown_percent << L"%";

	const s32 W = (s32)screensize.X;
	const s32 H = (s32)screensize.Y;
	core::rect<s32> fullrect(0, 0, W, H);

	// Dark base veil, then soft gradients at the top and bottom so the texts
	// stay readable while the screenshot keeps its colour tones.
	driver->draw2DRectangle(video::SColor(58, 0, 0, 0), fullrect, &fullrect);
	{
		const s32 bands = 24;
		const s32 top_h = std::max<s32>(1, (s32)(H * 0.24f));
		const s32 bot_h = std::max<s32>(1, (s32)(H * 0.32f));
		auto drawBand = [&](s32 y0, s32 y1, int alpha) {
			if (alpha <= 0 || y1 <= y0)
				return;
			core::rect<s32> r(0, y0, W, y1);
			driver->draw2DRectangle(video::SColor(alpha, 0, 0, 0), r, &fullrect);
		};
		for (s32 i = 0; i < bands; i++) {
			const f32 t0 = (f32)i / (f32)bands;
			const f32 t1 = (f32)(i + 1) / (f32)bands;
			// Top: dark at the top edge, fades to transparent.
			const f32 kt = 1.0f - (t0 + t1) * 0.5f;
			drawBand((s32)(t0 * top_h), (s32)(t1 * top_h),
					(int)(150.0f * kt * kt));
			// Bottom: transparent to dark at the bottom edge.
			const f32 kb = (t0 + t1) * 0.5f;
			drawBand(H - bot_h + (s32)(t0 * bot_h),
					H - bot_h + (s32)(t1 * bot_h),
					(int)(190.0f * kb * kb));
		}
	}

	// Pixel sizes are divided by the display density inside the font engine,
	// so text stays proportional to the screen on high density phones.
	const float density = std::max(0.25f, RenderingEngine::getDisplayDensity() *
			g_settings->getFloat("gui_scaling"));
	const auto make_font = [&](float px, bool bold) -> gui::IGUIFont * {
		const unsigned int sz = (unsigned int)std::max(1.0f,
				std::round(px / density));
		return g_fontengine->getFont(FontSpec(sz, FM_Standard, bold, false));
	};
	const s32 pad = std::max<s32>(14, (s32)(H * 0.042f));
	const s32 bar_h = std::max<s32>(3, (s32)(H * 0.0045f));
	const float brand_px = std::max(20.0f, H * 0.060f);
	const float sub_px = std::max(10.0f, H * 0.0185f);
	const float status_px = std::max(14.0f, H * 0.030f);
	const float credit_px = std::max(10.0f, H * 0.019f);

	auto *brand_font = make_font(brand_px, true);
	auto *sub_font = make_font(sub_px, true);
	auto *status_font = make_font(status_px, true);
	auto *credit_font = make_font(credit_px, false);

	auto draw_text = [&](gui::IGUIFont *font, const std::wstring &txt,
			s32 x, s32 y, video::SColor color) {
		if (!font || txt.empty())
			return;
		const core::stringw wtext(txt.c_str());
		const core::dimension2d<u32> dim = font->getDimension(wtext.c_str());
		const s32 shadow = std::max<s32>(1, (s32)(H * 0.0022f));
		const s32 w = (s32)dim.Width + 4;
		const s32 h = (s32)dim.Height + 4;
		core::rect<s32> shadow_rect(x + shadow, y + shadow,
				x + shadow + w, y + shadow + h);
		core::rect<s32> rect(x, y, x + w, y + h);
		font->draw(wtext, shadow_rect, video::SColor(200, 0, 0, 0),
				false, false, &fullrect);
		font->draw(wtext, rect, color, false, false, &fullrect);
	};

	// Top-left: logo, "LuaCraft" and the subtitle.
	if (!m_load_logo_texture) {
		const std::string logo_path = porting::path_share + DIR_DELIM +
				"textures" + DIR_DELIM + "base" + DIR_DELIM + "pack" +
				DIR_DELIM + "lp_logo.png";
		m_load_logo_texture = driver->getTexture(logo_path.c_str());
	}
	const s32 logo_side = (s32)(H * 0.080f);
	s32 text_x = pad;
	s32 block_y = pad;
	if (m_load_logo_texture) {
		const core::dimension2d<u32> ts = m_load_logo_texture->getOriginalSize();
		const core::rect<s32> logo_rect(pad, pad, pad + logo_side,
				pad + logo_side);
		driver->draw2DImage(m_load_logo_texture, logo_rect,
				core::rect<s32>(0, 0, ts.Width, ts.Height), &fullrect,
				nullptr, true);
		text_x = pad + logo_side + (s32)(H * 0.024f);
	} else {
		block_y = pad;
	}
	const core::dimension2d<u32> bdim =
			brand_font ? brand_font->getDimension(L"LuaCraft") :
			core::dimension2d<u32>(0, 0);
	const core::dimension2d<u32> sdim =
			sub_font ? sub_font->getDimension(L"ANDROID CLIENT") :
			core::dimension2d<u32>(0, 0);
	const s32 block_h = (s32)bdim.Height + (s32)(sub_px * 0.35f) +
			(s32)sdim.Height;
	const s32 brand_y = block_y + std::max<s32>(0,
			(logo_side - block_h) / 2);
	draw_text(brand_font, L"LuaCraft", text_x, brand_y,
			video::SColor(255, 255, 255, 255));
	draw_text(sub_font, L"ANDROID CLIENT", text_x + 2,
			brand_y + (s32)bdim.Height + (s32)(sub_px * 0.35f),
			video::SColor(255, 200, 200, 200));

	// Bottom texts sit above the progress bar.
	const s32 text_bottom = H - pad - bar_h - (s32)(H * 0.012f);

	// Bottom-left: image credit (or bottom_text when given).
	const std::wstring credit = bottom_text.empty() ?
			std::wstring(bg_credits[bg_index]) : bottom_text;
	if (credit_font) {
		const core::dimension2d<u32> dim =
				credit_font->getDimension(credit.c_str());
		draw_text(credit_font, credit, pad,
				text_bottom - (s32)dim.Height,
				video::SColor(255, 190, 190, 190));
	}

	// Bottom-right: current loading step and progress.
	if (status_font) {
		const std::wstring s = status.str();
		const core::dimension2d<u32> dim = status_font->getDimension(s.c_str());
		draw_text(status_font, s,
				W - pad - (s32)dim.Width,
				text_bottom - (s32)dim.Height,
				video::SColor(255, 245, 245, 245));
	}

	// Full-width progress bar on the bottom edge, with a small marker at the
	// current position.
	{
		const int track_a = 70;
		driver->draw2DRectangle(video::SColor(track_a, 255, 255, 255),
				core::rect<s32>(0, H - bar_h, W, H), &fullrect);
		const s32 fill_w = (s32)((f32)W * std::clamp(m_load_shown_percent / 100.0f,
				0.0f, 1.0f));
		if (fill_w > 0) {
			driver->draw2DRectangle(video::SColor(255, 255, 255, 255),
					core::rect<s32>(0, H - bar_h, fill_w, H), &fullrect);
		}
		const s32 marker_w = std::max<s32>(4, (s32)(W * 0.004f));
		const s32 marker_x = std::clamp(fill_w - marker_w / 2, 0, W - marker_w);
		driver->draw2DRectangle(video::SColor(255, 255, 255, 255),
				core::rect<s32>(marker_x, H - bar_h * 3, marker_x + marker_w,
						H), &fullrect);
	}

	driver->endScene();
}

std::vector<video::E_DRIVER_TYPE> RenderingEngine::getSupportedVideoDrivers()
{
	// Only check these drivers. We do not support software and D3D in any capacity.
	// ordered by preference (best first)
	static const video::E_DRIVER_TYPE glDrivers[] = {
		video::EDT_OPENGL3,
		video::EDT_OPENGL,
		video::EDT_OGLES2,
		video::EDT_NULL,
	};
	std::vector<video::E_DRIVER_TYPE> drivers;

	for (auto driver : glDrivers) {
		if (IrrlichtDevice::isDriverSupported(driver))
			drivers.push_back(driver);
	}

	return drivers;
}

void RenderingEngine::initialize(Client *client, Hud *hud)
{
	const std::string &draw_mode = g_settings->get("3d_mode");
	core.reset(createRenderingCore(draw_mode, m_device, client, hud));
}

void RenderingEngine::finalize()
{
	core.reset();
}

void RenderingEngine::draw_scene(video::SColor skycolor, bool show_hud,
		bool draw_wield_tool, bool draw_crosshair)
{
	core->draw(skycolor, show_hud, draw_wield_tool, draw_crosshair);
}

const VideoDriverInfo &RenderingEngine::getVideoDriverInfo(video::E_DRIVER_TYPE type)
{
	static const std::unordered_map<int, VideoDriverInfo> driver_info_map = {
		{(int)video::EDT_NULL,    {"null",    "NULL Driver"}},
		{(int)video::EDT_OPENGL,  {"opengl",  "OpenGL (legacy)"}},
		{(int)video::EDT_OPENGL3, {"opengl3", "OpenGL 3+"}},
		{(int)video::EDT_OGLES2,  {"ogles2",  "OpenGL ES 2"}},
	};
	return driver_info_map.at((int)type);
}

void RenderingEngine::showErrorMessageBox(const std::string &message)
{
	auto *device = s_singleton ? s_singleton->m_device : nullptr;
	::showErrorMessageBox(device, PROJECT_NAME_C, message.c_str());
}

float RenderingEngine::getDisplayDensity()
{
	float user_factor = g_settings->getFloat("display_density_factor", 0.5f, 5.0f);
#ifndef __ANDROID__
	float dpi = get_raw_device()->getDisplayDensity();
	if (dpi == 0.0f)
		dpi = 96.0f;
	return std::max(dpi / 96.0f * user_factor, 0.5f);
#else // __ANDROID__
	return porting::getDisplayDensity() * user_factor;
#endif // __ANDROID__
}

void RenderingEngine::autosaveScreensizeAndCo(
		const core::dimension2d<u32> initial_screen_size,
		const bool initial_window_maximized)
{
	if (!g_settings->getBool("autosave_screensize"))
		return;

	// Note: If the screensize or similar hasn't changed (i.e. it's the same as
	// the setting was when luanti started, as given by the initial_* parameters),
	// we do not want to save the thing. This allows users to also manually change
	// the settings.

	// Don't save the fullscreen size, we want the windowed size.
	bool fullscreen = RenderingEngine::get_raw_device()->isFullscreen();
	// Screen size
	const core::dimension2d<u32> current_screen_size =
		RenderingEngine::get_video_driver()->getScreenSize();
	// Don't replace good value with (0, 0)
	if (!fullscreen &&
			current_screen_size != core::dimension2d<u32>(0, 0) &&
			current_screen_size != initial_screen_size) {
		g_settings->setU16("screen_w", current_screen_size.Width);
		g_settings->setU16("screen_h", current_screen_size.Height);
	}

	// Window maximized
	const bool is_window_maximized = RenderingEngine::get_raw_device()
			->isWindowMaximized();
	if (is_window_maximized != initial_window_maximized)
		g_settings->setBool("window_maximized", is_window_maximized);
}
