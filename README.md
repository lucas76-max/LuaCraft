<div align="center">
    <img src="textures/base/pack/lp_logo.png" width="140" alt="LuaCraft logo">
    <h1>LuaCraft</h1>
    <p><strong>Unofficial Luanti client for Android — based on Luanti 5.18.1</strong></p>
    <p>Monochrome menu, customizable touch controls, multiple accounts and in-app updates.</p>
</div>

---

## Overview

LuaCraft is a modified version of the [Luanti](https://www.luanti.org) Android
client. The engine, the games, the mods and the servers are still Luanti 5.18.1.
The changes are in the menu interface, the touch controls, account handling,
the Android app identity and the update system.

- Android package: `org.luantiplus.client`
- App label: **LuaCraft**
- App version: **V0** (`versionName V0`, `versionCode 1`)
- Engine version: Luanti 5.18.1
- Minimum Android version: Android 5.0 (API 21)
- Graphics: OpenGL ES 2.0 or newer
- Shipped ABI: `arm64-v8a` (64-bit ARM devices)

> LuaCraft is an unofficial project. It is not made or supported by the Luanti
> team. Luanti is licensed under the LGPL-2.1-or-later; see `LICENSE.txt` and
> `COPYING.LESSER`.

## Features

### Native main menu (C++)

The main menu is drawn in C++ by the engine (Irrlicht 2D) in
`GUILuantiPlusMenu` (`src/gui/guiLuantiPlusMenu.cpp`), inside `libluanti.so`.
Lua is still used for games, mods and in-game formspecs.

The menu has five working screens: **Home**, **Multiplayer**,
**Solo & Hosting**, **Content & Mods** and **About & Credits**.

- **Multiplayer**: server list sorted by player count, server description
  panel, favorites, direct connect (name, address, port, password), refresh,
  saved accounts per server, server search.
- **Solo & Hosting**: world list, play, host (port), new world, delete with
  confirmation.
- **Content & Mods**: installed games, mods and texture packs; enable,
  disable, move up/down, uninstall with confirmation; ContentDB browser.
- **Settings**: native C++ screen inside the same menu (drawn in
  `GUILuantiPlusMenu`). The left sidebar lists the settings pages grouped by
  section (In-game, Touch controls, Gamepad, Interface, Language, Saved
  logins, then the Luanti pages); the right card shows one page at a time with
  a heading, a search field, toggle buttons, minus/plus steppers, text fields,
  chips and reset icons, plus the Advanced settings / Technical names
  switches. The data comes from Lua through the bridge (`settings_model` and
  `settings_action`), so the native screen and the in-game settings dialog
  share one model (`lp_settings` in `builtin/common/settings/dlg_settings.lua`).
- **In-game settings** (pause menu and classic fallback): rendered from the
  same model with the monochrome LuaCraft theme, and classic Lua dialogs
  (`builtin/fstk/dialog.lua`) now use the themed background and table styles
  automatically. The in-game Change Password dialog and the touch layout
  editor use the monochrome Irrlicht skin.
- **Classic menu**: still available as a fallback and for all legacy
  functions; it uses the same monochrome theme.

The C++ menu does not duplicate Lua logic. It calls the global Lua function
`luacraft_call(func, argjson)` (bridge `builtin/mainmenu/luacraft_bridge.lua`)
to reuse `serverlistmgr`, `pkgmgr`, `gamedata` and `core.start()`.

- Monochrome palette: black, white and grey (`#050505`, `#FFFFFF`, `#9A9A9A`,
  `#1E1E1E`, white main button `#F2F2F2` with black text).
- Background: 65 color game screenshots from Wikimedia Commons, managed by
  `LPShots` (`src/gui/lpShots.cpp`, list in
  `textures/base/pack/luantiplus_shots.json`). 12 are included in the APK;
  53 are downloaded only when shown, with a 10-file disk cache.
- Cross-fade, title bar slide and local fade animations; no full-screen dark
  flash when switching sections.
- Screenshot credit shown in the menu footer.
- Setting: `luantiplus_native_menu=true` (default).

### Native pause menu (C++)

`GUILuaCraftPauseMenu` (`src/gui/guiLuaCraftPause.h/.cpp`) is a modal native
menu that pauses the game:

- Black gradient background only, no formspec.
- Left column: **LUACRAFT** brand, "Game paused", mode (Singleplayer /
  Hosting server / Remote server), server, world and account information,
  **Continue**, **Change Password** (remote server), **Settings**,
  **Exit to Menu**, **Exit to OS**.
- Slide-in animation; Back or Continue resumes the game.
- **Settings** opens the in-game settings dialog with the LuaCraft theme.

### Loading screen (C++)

The loading screen (`RenderingEngine::draw_load_screen` in
`src/client/renderingengine.cpp`) shows:

- A color screenshot background from the 65 `LPShots` images, changed every
  6 seconds with slow zoom, plus a light overlay and captions.
- LuaCraft logo, name and "ANDROID CLIENT" subtitle.
- Current step and percentage (for example "Media - 56%").
- Image credit (author, license, Wikimedia Commons).
- White progress bar along the bottom edge; it never goes backwards and
  reaches 100% before loading ends.
- No black fade flashes between loading steps.

### Touch controls

Touch controls are adapted from Garud Client:

- **Top center**: pause, minimap, range, camera.
- **Top right**: chat and menu (overflow) button.
- **Right side**: drop, inventory, sneak.
- **Bottom right**: aux1, jump, sneak, inventory.
- **Bottom left**: fixed virtual joystick (default).
- **Overflow button**: zoom, fly, fast, noclip, debug, show/hide chat.
  No cheat module is included.
- Joystick: 8 digital directions, stick can slide outside the button.
- Tap and hold: `touch_long_tap_delay=500` ms; tap places, hold digs.
- **Layout editor**: move, resize, show or hide buttons.
- **Touch UI settings**: button scale, opacity, long tap delay.
- **Double-tap Jump = fly**: enabled by default (`doubletap_jump`), can be
  disabled in settings.
- 24 touch textures `lp_t_*`, adapted from Garud Client / MultiCraft.
- Physical gamepad support (Android gamepad API).

### Accounts, security and updates

- **Multiple accounts per server**: save several logins for a server and pick
  one when joining. Saved passwords are stored in an encrypted Android
  Keystore vault, never in plain text.
- **Delete login**: asks for confirmation before removing a saved login.
- **In-app update**: checks the latest GitHub release of this repository,
  downloads the APK and opens the Android installer. The default URL is
  `https://api.github.com/repos/lucas76-max/LuaCraft/releases/latest`
  and can be overridden with the setting `lp_update_url`. The updater picks
  the first release asset whose name ends with `.apk`. It compares the release
  tag with the installed version. The `V0` tag matches the installed V0 app
  (state "Up to date"). For the next release, use a higher tag such as `V1`
  or `v1.0.0` so the app offers it.
- **Interface scale**: `lp_ui_scale` and `gui_scaling` adapt the interface to
  the screen.
- **Media bitrate**: limit the download quality of remote media.
- **Useful settings**: FPS limit, touch settings and screen settings in one
  place.
- **Android identity**: label LuaCraft, own launcher icon, black splash
  screen, and assets extracted again after each APK update.

## Screenshots

These previews come from the HTML mockup in `tools/ui-preview/` (same layout,
texts and styles as the C++ code). They are not device screenshots.

| Preview |
| --- |
| ![Main menu - Home](preview_menu_home.png) |
| ![Main menu - Multiplayer](preview_menu_multiplayer.png) |
| ![Main menu - Solo and Hosting](preview_menu_solo.png) |
| ![Main menu - Content and Mods](preview_menu_content.png) |
| ![Main menu - About and Credits](preview_menu_about.png) |
| ![Pause menu](preview_pause.png) |
| ![Loading screen](preview_loading.png) |
| ![In game touch controls](preview_game.png) |

## Install the APK

1. Open the [Releases page](https://github.com/lucas76-max/LuaCraft/releases/latest).
2. Download `LuaCraft-V0-arm64-v8a-release.apk`.
3. Allow installation from unknown sources for your browser or file manager.
4. Open the APK and install it.

**Warning**: the old debug APK (`dist/LuantiPlus-5.18.1-arm64-v8a-debug.apk`)
is signed with the Android debug key. The release APK uses a different key.
Android cannot install the release APK over the debug APK. Uninstall the debug
APK first. This deletes `Android/data/org.luantiplus.client` (worlds, settings
and saved logins). Back up your worlds first.

Release V0:

- File: `LuaCraft-V0-arm64-v8a-release.apk`
- Size: 20,961,176 bytes
- SHA-256: `64c570769396af227eb3c9f4ccc4ecb76bbc614580d86fdb1a18c57997a77834`
- Package `org.luantiplus.client`, `versionName V0`, `versionCode 1`
- Signed with the LuaCraft release key (APK signature scheme v1 and v2)
- `android:debuggable` is not set

Technical risks of a V0 release:

- The app has not been tested on a real phone by the author. Check the touch
  controls, the menu, the game and the update flow on your device.
- The in-app update check needs a public GitHub repository. With a private
  repository, GitHub returns 404 and the update check fails. It works after
  the repository becomes public.
- Only `arm64-v8a` is shipped. 32-bit ARM phones cannot install this APK.

## Build from source

### Prerequisites

- Linux or macOS (Windows with WSL works too)
- JDK 17 or newer (JDK 21 tested)
- Android SDK (compile SDK 36, build-tools 36.0.0)
- `gettext` tools (`msgfmt`) in `PATH`
- CMake and Ninja (Gradle can download them)
- Internet connection: Gradle downloads the Android NDK
  (30.0.16248370), CMake and dependencies
- Optional: Android Studio

If you use an existing SDK, create `android/local.properties`:

```properties
sdk.dir=/path/to/android-sdk
```

More details are in `doc/android.md`.

### Debug build

```bash
cd android
./gradlew assembleDebug -Pandroid.injected.build.abi=arm64-v8a
```

The APK is written to `android/app/build/outputs/apk/debug/`.

Remove `-Pandroid.injected.build.abi=arm64-v8a` to build all ABIs
(`armeabi-v7a`, `arm64-v8a`, `x86`, `x86_64`).

### Release build

Release builds use the same Gradle task. Minification and resource shrinking
are disabled on purpose: the native engine calls Java methods by name through
JNI, and R8 would break them.

To sign a release build, create a keystore and a local properties file.
These files are **not** in the repository:

```bash
keytool -genkeypair -v -keystore android/luacraft-release.jks \
  -alias luacraft -keyalg RSA -keysize 2048 -validity 10000
```

Create `android/keystore.properties`:

```properties
keystore=luacraft-release.jks
keystore.password=YOUR_STORE_PASSWORD
key=luacraft
key.password=YOUR_KEY_PASSWORD
```

Then build:

```bash
cd android
./gradlew assembleRelease -Pandroid.injected.build.abi=arm64-v8a
```

The signed APK is written to
`android/app/build/intermediates/apk/release/app-arm64-v8a-release.apk`.
Copy it to `dist/` (ignored by git) and attach it to the GitHub release.

If `android/keystore.properties` is missing, the release build is unsigned.

### Test APK from GitHub Actions

The `android` workflow also builds installable debug-signed APKs and uploads
them as the `LuaCraft-test-arm64-v8a-debug` artifact (a zip that contains
`app-arm64-v8a-debug.apk` for arm64 phones), next to the unsigned release
APKs. Open the workflow run in the **Actions** tab of the repository and
download the artifact from the **Artifacts** section. This test APK is not a
public release.

Check a release APK:

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump badging app-arm64-v8a-release.apk
$ANDROID_HOME/build-tools/36.0.0/apksigner verify --verbose --print-certs app-arm64-v8a-release.apk
$ANDROID_HOME/build-tools/36.0.0/zipalign -c 4 app-arm64-v8a-release.apk
```

### Repository layout

| Path | Content |
| --- | --- |
| `src/` | Luanti C++ engine and LuaCraft changes (native menu, pause menu, loading screen, touch controls) |
| `builtin/` | Lua built-in main menu, theme, bridge, settings and dialogues |
| `client/` | Client shaders and client-side code |
| `android/` | Android Gradle project, Java code, manifest, resources |
| `po/` | Translations (source `.po` files, compiled to `.mo` at build time) |
| `textures/` | Menu, touch and base textures |
| `doc/` | Luanti documentation (`doc/android.md`, Lua API, etc.) |
| `tools/ui-preview/` | Interactive HTML mockup of the menu, pause menu, loading screen and touch overlay |
| `licenses/` | Full texts of third-party licenses (LGPL-3.0, CC BY-SA 3.0, CC BY-SA 4.0) |
| `dist/` | Local output directory for APKs (ignored by git) |

Main LuaCraft files:

| File | Role |
| --- | --- |
| `src/gui/guiLuantiPlusMenu.h`, `.cpp` | Native main menu (5 screens, lists, fields, actions, dialogs) |
| `src/gui/guiLuaCraftPause.h`, `.cpp` | Native pause menu |
| `src/gui/guiEngine.h`, `.cpp` | Native menu display, `luacraftCall` bridge, Android text input |
| `src/script/cpp_api/s_mainmenu.h`, `.cpp` | `ScriptApiMainMenu::luacraftCall()` |
| `builtin/mainmenu/luacraft_bridge.lua` | JSON bridge from C++ to Lua menu data and actions |
| `src/client/renderingengine.h`, `.cpp` | Native loading screen |
| `src/client/game_formspec.cpp` | Opens the native pause menu and in-game settings |
| `src/gui/lpShots.h`, `.cpp` | 65 screenshots: dynamic loading, 10-file cache, credits |
| `src/gui/touchscreenlayout.h`, `.cpp`, `touchcontrols.h`, `.cpp` | Garud layout, scales, touch buttons, joystick, overflow |
| `src/defaultsettings.cpp` | LuaCraft defaults (`luantiplus_native_menu`, `doubletap_jump`, touch delays) |
| `builtin/mainmenu/luantiplus_theme.lua`, `dlg_settings.lua`, `lp_logins.lua` | Theme, settings model/dialog, saved logins |
| `android/build.gradle` | Luanti 5.18.1 engine version and LuaCraft app version (`appVersionName`, `appVersionCode`) |
| `android/app/build.gradle` | Android app config, signing, assets and translations |
| `android/app/src/main/java/net/minetest/minetest/GameActivity.java` | Android integration, encrypted login vault, in-app updater |
| `android/app/src/main/java/net/minetest/minetest/MainActivity.java` | Splash screen and asset extraction after updates |

## Licenses

LuaCraft is distributed under free licenses. There is no warranty.

- **LuaCraft code changes**: GNU Lesser General Public License, version 2.1 or
  later (`COPYING.LESSER`, full text in `doc/lgpl-2.1.txt`), same as Luanti.
- **Luanti engine, base game assets and fonts**: see `LICENSE.txt`
  (LGPL-2.1-or-later, CC BY-SA 3.0 media, Irrlicht license, Lua MIT, fonts).
- **Garud Client code adaptation**: LGPL-3.0-or-later, full text in
  `licenses/LGPL-3.0.txt`.
- **MultiCraft / Garud touch textures** (Zughy and MultiCraft Development
  Team): CC BY-SA 4.0, full text in `licenses/CC-BY-SA-4.0.txt`.
- **Menu and loading screenshots** (Wikimedia Commons): CC BY-SA 3.0,
  CC BY-SA 4.0, CC BY 3.0 or GPLv3, per image. See `CREDITS.md` and
  `licenses/CC-BY-SA-3.0.txt` / `licenses/CC-BY-SA-4.0.txt`.
- **LuaCraft logo and menu textures**: CC BY-SA 4.0 unless noted in
  `LICENSE.txt`.
- **No cheat module** from Garud Client is included.

See `CREDITS.md` for the complete list of third-party assets and authors, and
`LICENSE.txt` for the Luanti license notices.

## Credits

- **Luanti** — engine and base assets, by the Luanti team and contributors
  (https://www.luanti.org).
- **Garud Client** (Astra0081X) and **MultiCraft** — touch control layout,
  formulas and textures.
- **Wikimedia Commons contributors** — the 65 background screenshots, listed
  in `CREDITS.md`.
- **LuaCraft** — menu, loading screen, pause menu, accounts, updater and
  Android integration, by lucas76-max.

## Report a bug

Open an issue on GitHub:
<https://github.com/lucas76-max/LuaCraft/issues>

Please include:

- Phone model, Android version and app version (shown in the menu).
- What you did, step by step, and what you expected.
- What happened instead, with screenshots or a video if possible.
- The `debug.txt` log file from
  `Android/data/org.luantiplus.client/files/` (or the path shown in the app).
- The server name and the game or mod, if the bug happens in a game.

For security problems, use a private security advisory on GitHub instead of a
public issue.

## Documentation

The original Luanti documentation still applies: `doc/`,
`doc/android.md`, `doc/menu_lua_api.md`, `doc/lua_api.md`, and
<https://docs.luanti.org/>.
