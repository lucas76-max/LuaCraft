// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Background screenshots for the native menu and the loading screen.
// The list of 65 game screenshots lives in
// textures/base/pack/luantiplus_shots.json. Only 12 images are bundled in
// the APK; the other images are downloaded from Wikimedia Commons when they
// are shown, then kept in a small cache (10 files at most).

#pragma once

#include "irrlichttypes.h"

#include <string>
#include <vector>

namespace video {
class ITexture;
class IVideoDriver;
}

struct LPShotEntry {
	std::string file;    // bundled file name in textures/base/pack, or empty
	std::string remote;  // image URL for remote entries, or empty
	std::string title;
	std::string author;
	std::string license;
	std::string source;
	std::string url;     // Wikimedia Commons page
};

class LPShots
{
public:
	static LPShots &get();

	int count();
	const LPShotEntry &entry(int index);
	std::string creditLine(int index);
	int bundledCount() const { return m_bundled; }

	// Result of preload(): Ready = the image can be shown now,
	// Loading = a download is running, Failed = it cannot be shown.
	enum class PreloadResult { Ready, Loading, Failed };

	// Make sure the image `index` is available locally. Starts a download
	// when needed. Does not return the fallback image while loading.
	PreloadResult preload(video::IVideoDriver *driver, int index);

	// Returns the texture for `desired`. If it is a remote image that is not
	// cached yet, the download starts and the local fallback image is returned
	// instead (never two times the same bundled image while loading). `actual`
	// receives the index of the image really returned.
	video::ITexture *getTexture(video::IVideoDriver *driver, int desired,
			int *actual);

private:
	LPShots() = default;
	void load();
	void pump();
	void startDownload(int index);
	std::string cacheDir();
	std::string cachePath(int index);
	void pruneCache();
	int fallbackIndex(int desired) const;

	std::vector<LPShotEntry> m_entries;
	int m_bundled = 0;
	bool m_loaded = false;
	u64 m_caller = 0;
	u64 m_next_request = 1;
	int m_pending = -1;
	std::vector<u64> m_failed_until;
};
