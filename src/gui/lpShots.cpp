// LuaCraft
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "lpShots.h"

#include "config.h"
#include "filesys.h"
#include "httpfetch.h"
#include "irrlichttypes.h"
#include "porting.h"
#include "settings.h"
#include "util/string.h"

#include <IVideoDriver.h>
#include <json/json.h>

#include <algorithm>
#include <cstdio>
#include <fstream>
#include <sstream>
#include <sys/stat.h>
#include <vector>

namespace {

const int LP_SHOT_CACHE_MAX = 10;

bool hasImageSignature(const std::string &data)
{
	if (data.size() < 4)
		return false;
	const unsigned char *p = (const unsigned char *)data.data();
	// JPEG
	if (p[0] == 0xFF && p[1] == 0xD8 && p[2] == 0xFF)
		return true;
	// PNG
	if (p[0] == 0x89 && p[1] == 'P' && p[2] == 'N' && p[3] == 'G')
		return true;
	return false;
}

std::string urlExtension(const std::string &url)
{
	std::string path = url;
	size_t q = path.find('?');
	if (q != std::string::npos)
		path = path.substr(0, q);
	size_t h = path.find('#');
	if (h != std::string::npos)
		path = path.substr(0, h);
	std::string low = lowercase(path);
	if (low.size() >= 4 && low.compare(low.size() - 4, 4, ".png") == 0)
		return ".png";
	return ".jpg";
}

u64 fnv1a(const std::string &s)
{
	u64 h = 1469598103934665603ull;
	for (unsigned char c : s) {
		h ^= c;
		h *= 1099511628211ull;
	}
	return h;
}

} // namespace

LPShots &LPShots::get()
{
	static LPShots instance;
	return instance;
}

void LPShots::load()
{
	if (m_loaded)
		return;
	m_loaded = true;
	const std::string path = porting::path_share + DIR_DELIM + "textures" +
			DIR_DELIM + "base" + DIR_DELIM + "pack" + DIR_DELIM +
			"luantiplus_shots.json";
	std::string text;
	if (!fs::ReadFile(path, text)) {
		warningstream << "LPShots: cannot read " << path << std::endl;
		return;
	}
	Json::CharReaderBuilder builder;
	builder["collectComments"] = false;
	Json::Value root;
	std::istringstream iss(text);
	std::string errs;
	if (!Json::parseFromStream(builder, iss, &root, &errs) || !root.isArray()) {
		warningstream << "LPShots: invalid JSON: " << errs << std::endl;
		return;
	}
	for (const auto &v : root) {
		if (!v.isObject())
			continue;
		LPShotEntry e;
		auto str = [&](const char *key) -> std::string {
			const Json::Value &f = v[key];
			return f.isString() ? f.asString() : std::string();
		};
		e.file = str("file");
		e.remote = str("remote");
		e.title = str("title");
		e.author = str("author");
		e.license = str("license");
		e.source = str("source");
		e.url = str("url");
		if (e.file.empty() && e.remote.empty())
			continue;
		if (!e.file.empty())
			m_bundled = (int)m_entries.size() + 1;
		m_entries.push_back(std::move(e));
	}
	m_failed_until.assign(m_entries.size(), 0);
	verbosestream << "LPShots: " << m_entries.size() << " screenshots, "
			<< m_bundled << " bundled" << std::endl;
}

int LPShots::count()
{
	load();
	return (int)m_entries.size();
}

const LPShotEntry &LPShots::entry(int index)
{
	load();
	static const LPShotEntry empty;
	if (index < 0 || index >= (int)m_entries.size())
		return empty;
	return m_entries[index];
}

std::string LPShots::creditLine(int index)
{
	const LPShotEntry &e = entry(index);
	std::string out;
	if (!e.title.empty())
		out += e.title;
	if (!e.author.empty())
		out += (out.empty() ? "" : " - ") + e.author;
	if (!e.license.empty())
		out += (out.empty() ? "" : " - ") + e.license;
	if (!e.source.empty())
		out += (out.empty() ? "" : " - ") + e.source;
	return out;
}

std::string LPShots::cacheDir()
{
	return porting::path_cache + DIR_DELIM + "lp_shots";
}

std::string LPShots::cachePath(int index)
{
	load();
	if (index < 0 || index >= (int)m_entries.size())
		return "";
	const LPShotEntry &e = m_entries[index];
	if (e.remote.empty())
		return "";
	char name[32];
	std::snprintf(name, sizeof(name), "%016llx",
			(unsigned long long)fnv1a(e.remote));
	return cacheDir() + DIR_DELIM + std::string(name) +
			urlExtension(e.remote);
}

int LPShots::fallbackIndex(int desired) const
{
	if (m_bundled <= 0)
		return -1;
	return desired % m_bundled;
}

LPShots::PreloadResult LPShots::preload(video::IVideoDriver *driver, int index)
{
	if (!driver)
		return PreloadResult::Failed;
	load();
	const int n = (int)m_entries.size();
	if (index < 0 || index >= n)
		return PreloadResult::Failed;
	pump();
	const LPShotEntry &e = m_entries[index];
	if (!e.file.empty()) {
		const std::string path = porting::path_share + DIR_DELIM + "textures" +
				DIR_DELIM + "base" + DIR_DELIM + "pack" + DIR_DELIM + e.file;
		return driver->getTexture(path.c_str()) ?
				PreloadResult::Ready : PreloadResult::Failed;
	}
	if (!e.remote.empty()) {
		const std::string cache = cachePath(index);
		if (!cache.empty() && fs::IsFile(cache))
			return PreloadResult::Ready;
		const u64 now = porting::getTimeMs();
		const bool recently_failed = index < (int)m_failed_until.size() &&
				m_failed_until[index] > now;
		if (recently_failed)
			return PreloadResult::Failed;
		if (m_pending < 0)
			startDownload(index);
		return PreloadResult::Loading;
	}
	return PreloadResult::Failed;
}

video::ITexture *LPShots::getTexture(video::IVideoDriver *driver, int desired,
		int *actual)
{
	if (!driver)
		return nullptr;
	load();
	if (actual)
		*actual = desired;
	const int n = (int)m_entries.size();
	if (n <= 0)
		return nullptr;
	if (desired < 0 || desired >= n)
		desired = 0;
	pump();

	const LPShotEntry &e = m_entries[desired];
	if (!e.file.empty()) {
		const std::string path = porting::path_share + DIR_DELIM + "textures" +
				DIR_DELIM + "base" + DIR_DELIM + "pack" + DIR_DELIM + e.file;
		video::ITexture *tex = driver->getTexture(path.c_str());
		if (tex)
			return tex;
	} else if (!e.remote.empty()) {
		const std::string cache = cachePath(desired);
		if (!cache.empty() && fs::IsFile(cache)) {
			video::ITexture *tex = driver->getTexture(cache.c_str());
			if (tex)
				return tex;
			// Corrupt cache file: remove it and download again.
			fs::DeleteSingleFileOrEmptyDirectory(cache);
		}
		const u64 now = porting::getTimeMs();
		const bool recently_failed = desired < (int)m_failed_until.size() &&
				m_failed_until[desired] > now;
		if (m_pending < 0 && !recently_failed)
			startDownload(desired);
	}

	// Not ready yet: show a bundled image while the download runs.
	int fb = fallbackIndex(desired);
	if (fb >= 0 && fb < n) {
		const LPShotEntry &fe = m_entries[fb];
		if (!fe.file.empty()) {
			const std::string path = porting::path_share + DIR_DELIM +
					"textures" + DIR_DELIM + "base" + DIR_DELIM + "pack" +
					DIR_DELIM + fe.file;
			video::ITexture *tex = driver->getTexture(path.c_str());
			if (tex) {
				if (actual)
					*actual = fb;
				return tex;
			}
		}
	}
	return nullptr;
}

void LPShots::startDownload(int index)
{
#if !USE_CURL
	(void)index;
	return;
#else
	if (index < 0 || index >= (int)m_entries.size())
		return;
	const std::string url = m_entries[index].remote;
	if (url.empty())
		return;
	if (m_caller == 0)
		m_caller = httpfetch_caller_alloc();
	HTTPFetchRequest req;
	req.url = url;
	req.caller = m_caller;
	req.request_id = m_next_request++;
	req.timeout = 30000;
	req.connect_timeout = 15000;
	req.method = HTTP_GET;
	req.quiet = true;
	req.extra_headers.push_back("Accept: image/*");
	req.useragent = std::string("LuaCraft/") + VERSION_STRING;
	httpfetch_async(req);
	m_pending = index;
#endif
}

void LPShots::pump()
{
#if USE_CURL
	if (m_pending < 0 || m_caller == 0)
		return;
	HTTPFetchResult res;
	while (httpfetch_async_get(m_caller, res)) {
		const int idx = m_pending;
		m_pending = -1;
		const bool ok = res.good() && res.data.size() > 4096 &&
				hasImageSignature(res.data);
		if (ok && idx >= 0 && idx < (int)m_entries.size()) {
			const std::string cache = cachePath(idx);
			if (!cache.empty()) {
				fs::CreateAllDirs(cacheDir());
				const std::string tmp = cache + ".part";
				std::ofstream out(tmp, std::ios::binary | std::ios::trunc);
				if (out.good()) {
					out.write(res.data.data(), (std::streamsize)res.data.size());
					out.close();
					std::remove(cache.c_str());
					std::rename(tmp.c_str(), cache.c_str());
					pruneCache();
					verbosestream << "LPShots: cached " << m_entries[idx].title
							<< " (" << res.data.size() << " bytes)" << std::endl;
				} else {
					std::remove(tmp.c_str());
				}
			}
		} else if (idx >= 0 && idx < (int)m_failed_until.size()) {
			m_failed_until[idx] = porting::getTimeMs() + 120000;
			warningstream << "LPShots: download failed for "
					<< m_entries[idx].url << " (" << res.response_code
					<< ")" << std::endl;
		}
	}
#endif
}

void LPShots::pruneCache()
{
#ifndef _WIN32
	const std::string dir = cacheDir();
	std::vector<std::pair<time_t, std::string>> files;
	for (const auto &node : fs::GetDirListing(dir)) {
		if (node.dir)
			continue;
		const std::string full = dir + DIR_DELIM + node.name;
		struct stat st;
		if (stat(full.c_str(), &st) == 0)
			files.emplace_back(st.st_mtime, full);
	}
	std::sort(files.begin(), files.end());
	while ((int)files.size() > LP_SHOT_CACHE_MAX) {
		fs::DeleteSingleFileOrEmptyDirectory(files.front().second);
		files.erase(files.begin());
	}
#endif
}
