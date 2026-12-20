<div align="center">
    <img src="textures/base/pack/lp_logo.png" width="140" alt="Logo LuaCraft">
    <h1>LuaCraft</h1>
    <p><strong>Client Android basé sur Luanti 5.18.1 — nom temporaire</strong></p>
    <p>Menu principal monochrome (noir, blanc, gris) et contrôles tactiles repris de Garud Client.</p>
</div>

---

## Présentation

LuaCraft est une version modifiée du client Luanti pour Android. Le moteur, les
jeux, les mods et les serveurs restent ceux de Luanti 5.18.1. Les changements
portent sur l'interface du menu, les contrôles tactiles et l'identité de
l'application Android.

> LuaCraft est un projet non officiel. Luanti est développé par la communauté
> Luanti (voir `LICENSE.txt` et `COPYING.LESSER`, licence LGPL-2.1-or-later).

## Ce qui change

### Menu principal natif (prototype C++)

Le nouveau menu principal est dessiné en C++ par le moteur (Irrlicht 2D),
dans la classe `GUILuantiPlusMenu` (`src/gui/guiLuantiPlusMenu.cpp`), compilée
dans `libluanti.so`. Le Lua reste utilisé pour le jeu, les mods et les
formspecs en jeu.

Réglage : `luantiplus_native_menu=true` (valeur par défaut). Le menu natif
s'affiche par-dessus le menu Lua classique. Le bouton **Settings** et le
bouton **Open classic menu (temporary)** (écrans Home et About) rendent la
main au menu classique.

Les cinq écrans sont **fonctionnels** en C++ : **Home**, **Multiplayer**,
**Solo & Hosting**, **Content & Mods**, **About & Credits**.

Données et actions : le C++ n'écrit pas de logique Lua en double. Il appelle
la fonction globale Lua `luacraft_call(func, argjson)` (pont
`builtin/mainmenu/luacraft_bridge.lua`, JSON via `core.write_json` /
`core.parse_json`), qui réutilise `serverlistmgr`, `pkgmgr`, `gamedata` et
`core.start()`.

- **Multiplayer** : liste plus haute (5 lignes visibles), triée par nombre de
  joueurs décroissant, nombre de joueurs affiché à droite de chaque serveur,
  panneau de description du serveur sélectionné sous la liste, favoris et
  serveurs publics, défilement tactile et molette, lignes correctement
  coupées au bord de la liste, champs **Name / Address / Port / Password**
  avec clavier Android natif, boutons **Join**, **Add / Remove favorite**,
  **Refresh** (liste actualisée toutes les 2,5 s).
- **Solo & Hosting** : liste des mondes (`core.get_worlds()`), champs
  **Name** et **Host port**, boutons **Play**, **Host: OFF/ON**, **New world**
  (nom + choix du jeu avec `<` `>`), **Delete** (confirmation).
- **Content & Mods** : onglets **Games / Mods / Texture packs**, liste et
  panneau de détails (titre, auteur, description, état), boutons **Enable /
  Disable**, **Move up / Move down** (packs de textures), **Uninstall**
  (confirmation), **Browse ContentDB** (ouvre le navigateur ContentDB
  classique pour l'installation).
- **About & Credits** : crédits des captures Wikimedia Commons (deux
  colonnes).
- **Réglages et ContentDB** : mêmes cadre et style que le menu natif
  (`lp_theme.dialog_body` : capture de fond en couleur, voile sombre, boutons
  et champs monochromes, pages de réglages en boutons blancs/gris,
  catégories ContentDB et cartes de paquets arrondies).
- Dialogues encore classiques : renommage, configuration de monde avancée,
  installation de paquets.

- Style monochrome pour l'interface : noir, blanc, gris (`#050505`, `#FFFFFF`,
  `#9A9A9A`, `#B8B8B8`, `#1E1E1E`), bouton principal blanc `#F2F2F2` à texte
  noir.
- Fond : **12 captures de jeu en couleur** (Wikimedia Commons), en zoom lent
  (24 s, échelle 1,12 à 1,24) en boucle, voile léger. L'image change à chaque
  changement de section et toutes les 20 s, jamais deux fois de suite la même.
- Textes agrandis d'environ 15 % par rapport à la version précédente, champs
  texte et lignes de liste compris.
- Titres des sections poussés à gauche, chacun indépendant, sans grand
  rectangle de fond ; barre blanche sur le titre actif ; contenu à droite.
- Changement de section instantané (plus de clignotement sombre sur tout
  l'écran) ; seul l'ouverture du menu a un léger fondu.
- Boutons **Settings** et **Open classic menu (temporary)** en bas à gauche.
- Échap revient à Home.

#### Crédits des captures de fond

Les douze images `textures/base/pack/lp_shot_1..12.jpg` viennent de Wikimedia
Commons. Elles gardent leurs couleurs d'origine et sont redimensionnées à
1600 px de large sans recadrage (licences CC BY-SA 3.0 et 4.0 : les versions
modifiées restent sous la même licence).

| Fichier | Œuvre | Auteur | Licence | Source |
| --- | --- | --- | --- | --- |
| `lp_shot_1.jpg` | Minetest Game 5.1.0 | Perttu Ahola, Minetest developers | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest_Game_Version_5.1.0.jpg> |
| `lp_shot_2.jpg` | Minetest 5.3.0, textures par défaut | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest-5.3.0-texture-default.jpg> |
| `lp_shot_3.jpg` | Minetest 5.2.0, capture 1 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot1.png> |
| `lp_shot_4.jpg` | Minetest 5.2.0, capture 4 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot4.png> |
| `lp_shot_5.jpg` | Minetest 0.5.5, jeu Exile | Dokimi, Mantar et al. | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest0.5.5%E2%80%93Game-Exile,A_shelter.jpeg> |
| `lp_shot_6.jpg` | Minetest 5.2.0, capture 2 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot2.png> |
| `lp_shot_7.jpg` | Minetest 5.2.0, capture 3 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot3.png> |
| `lp_shot_8.jpg` | Minetest screenshot | Perttu "celeron55" Ahola, Vanessa Ezekowitz et al. | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest_screenshot.png> |
| `lp_shot_9.jpg` | Minetest screenshot 2 | Kotolegokot | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest_screenshot_2.png> |
| `lp_shot_10.jpg` | Minetest screenshot Sans titre2 | cisoun | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_screenshot_Sans_titre2.jpg> |
| `lp_shot_11.jpg` | Nodecore (Minetest), capture | Aaron Suen (mod Nodecore), capture PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Nodecore_(Minetest)_Screenshot_20230121_125928.png> |
| `lp_shot_12.jpg` | Development test Minetest 5.6.1 | Minetest Team, capture PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Development_test_Minetest_5.6.1_Screenshot_20230103_181657.png> |

Les mêmes crédits sont affichés dans l'interface : écran About & Credits,
écran de chargement (bas gauche) et pied du menu (titre de l'image).

### Écran de chargement natif (C++)

`RenderingEngine::draw_load_screen` (`src/client/renderingengine.cpp`) est
réécrit :

- image de fond en couleur choisie au hasard parmi les 12 `lp_shot_N.jpg`,
  changée toutes les 6 s pendant le chargement (jamais deux fois de suite la
  même), zoom lent puis dézoom lent en boucle (24 s), voile léger et dégradés
  en haut et en bas ;
- logo LuaCraft, nom « LuaCraft » et sous-titre « ANDROID CLIENT » en haut à
  gauche ;
- étape en cours en bas à droite, par exemple « Media - 56% » ;
- source de l'image en bas à gauche (auteur, licence, Wikimedia Commons) ;
- barre de progression blanche pleine largeur sur le bord inférieur, avec un
  repère à la position courante ; la valeur ne recule jamais et la barre
  atteint 100 % avant la fin du chargement (les étapes réelles sont
  multipliées par 1,15 + 10) ;
- plus de fondu depuis le noir ni de clignotement : l'ancien code relançait
  un fondu noir à chaque appel avec `dtime = 0` (chargement des textures,
  shaders, nœuds), ce qui produisait des flashs noirs pendant le chargement ;
  une même session de chargement est maintenant détectée par le temps réel.

Les tailles de texte sont divisées par la densité d'affichage et `gui_scaling`
avant d'appeler le moteur de polices : les textes gardent la taille prévue
sur les écrans de téléphone à forte densité (le moteur multiplie sinon la
taille demandée par cette densité). Même correction dans le menu natif
(`guiLuantiPlusMenu.cpp`), ce qui règle les textes trop gros qui se
chevauchaient.

### Menu pause natif (C++)

`GameFormSpec::showPauseMenu()` (`src/client/game_formspec.cpp`) est réécrit
en formspec 6 monochrome : marque LUANTI+, titre « Game paused », sous-titre
du mode, boutons **Continue** (blanc), **Change password**, **Settings**,
**Exit to Menu**, **Exit to OS** à gauche ; cartes **Game info** et **Touch
controls** à droite ; version en pied de page.

### Menu classique (Lua, conservé)

Le menu Lua reste le menu de secours et l'accès à toutes les fonctions
actuelles. Tout le menu est en noir, blanc et gris : aucun turquoise, violet
ni bleu.

- Fond `#050505`, barre latérale `#080808`, cartes `#0D0D0D` bordées `#222222`,
  boutons `#151515`, bouton principal blanc `#F2F2F2` à texte noir.
- Barre latérale à gauche : logo, catégories **Join Game**, **Start Game**,
  **Content**, **About**, bouton **Settings**, version.
- Cartes arrondies et icônes blanches dessinées pour le thème (`lp_*`).
- **Join Game** : recherche, tableau des serveurs (favoris, publics,
  incompatibles ; colonnes ping, joueurs, icônes, nom), connexion directe
  (adresse, port, nom, mot de passe) et description du serveur sélectionné.
- **Start Game** : liste des mondes, actions (Delete, Select Mods, New),
  options du monde et du serveur hôte, bouton Play/Host ; barre de jeux en bas.
- **Content** : onglets Games / Mods / Texture packs, liste des paquets
  installés, panneau de détails (capture ou visuel de remplacement
  monochrome, description, dépendances) et boutons d'action sur une seule
  rangée sans chevauchement (Enable/Disable Texture Pack, Move Up/Down,
  Rename, Uninstall, Update).
- **About** : logo, version, lien luanti.org, partage du journal de débogage,
  crédits.
- Les gestionnaires existants (serveurs, mondes, paquets, ContentDB) et les
  dialogues (réglages, confirmation, ContentDB) sont conservés ; seul
  l'affichage change.
- Le menu classique utilise aussi les captures de fond, les crédits et un
  fondu entre onglets (`luantiplus_theme.lua`).

### Contrôles tactiles (reprise de Garud Client)

Les formules de position et de taille des boutons reprennent
`TouchScreenGUI::getButtonRect()` de Garud Client
(`src/gui/touchscreenlayout.cpp`, `src/gui/touchcontrols.cpp`).

- **En haut au centre** : pause, minimap, portée (range), caméra.
- **En haut à droite** : chat et bouton menu (hamburger).
- **À droite** : jeter (drop), puis aussi à droite inventaire et accroupi.
- **En bas à droite** : grappe A (aux1), saut (rond), accroupi, inventaire.
- **En bas à gauche** : joystick fixe par défaut (`fixed_virtual_joystick=true`).
- **Bouton menu (overflow)** : ouvre les contrôles supplémentaires (zoom,
  fly, fast, noclip, debug, afficher/masquer le chat). Aucun module de triche.
- **Joystick** : 8 directions digitales (formule d'angle de Garud), fond et
  poignée limités à 1,5 fois la taille du bouton, glissement possible hors du
  bouton.
- **Appui** : délai d'appui long `touch_long_tap_delay=500` ms, style TAP
  forcé (appui court = placer, maintien = creuser), répétition des boutons
  toutes les 1 s, aux1 si le doigt s'éloigne de plus de 1,5 bouton.
- **Textures** : 24 textures `lp_t_*` (boutons, joystick, icônes) reprises de
  Garud Client, en pastille sombre et pictogramme clair, lisibles sur le ciel
  comme sur l'eau.
- Les boutons tactiles `dig` et `place` ne sont pas proposés dans l'éditeur
  de disposition (le style TAP les remplace).

### Identité Android

- Nom affiché : **LuaCraft** (toutes les langues).
- Identifiant d'application : `org.luantiplus.client`.
- Icône de lanceur LuaCraft (`android/app/src/main/res/mipmap-*/ic_launcher.png`).
- Écran de démarrage sombre avec le logo et le nom (`drawable/background.png`,
  `bg.xml`) et un **spinner blanc qui tourne** sous le logo (plus de barre de
  chargement horizontale), voir `activity_main.xml` et `styles.xml`.
- Les autorités FileProvider utilisent `${applicationId}`.
- **Mise à jour** : l'application réextrait ses fichiers Lua, textures et
  traductions après chaque mise à jour de l'APK (comparaison de la date de
  mise à jour du paquet dans `MainActivity.java`), même si le numéro de
  version ne change pas. Ainsi le menu et les contrôles se mettent à jour
  sans désinstaller l'application.

## Aperçu visuel

Une maquette HTML interactive reproduit le menu natif, le menu pause,
l'écran de chargement et l'écran en jeu avec les mêmes coordonnées, textes
et styles que le code C++ :

```bash
python3 -m http.server 3000
# puis ouvrir http://localhost:3000/tools/ui-preview/index.html
```

Cinq modes : **Accueil** (menu natif, clic sur les titres pour changer de
section et voir le fondu), **En jeu**, **Pause**, **Chargement**,
**Comparer à Garud**. Le mode En jeu permet de tester le joystick, le
tap/maintien (500 ms), le glissement hors bouton et le bouton overflow. C'est
une démo visuelle : elle ne lance pas le moteur Luanti.

Captures incluses dans le dépôt :

| Fichier | Contenu |
| --- | --- |
| `preview_menu_home.png` | Menu natif, section Home |
| `preview_menu_multiplayer.png` | Menu natif, section Multiplayer |
| `preview_menu_solo.png` | Menu natif, section Solo & Hosting |
| `preview_menu_content.png` | Menu natif, section Content & Mods |
| `preview_menu_about.png` | Menu natif, section About & Credits |
| `preview_menu_fade.png` | Instant du fondu entre deux sections |
| `preview_pause.png` | Menu pause natif en jeu |
| `preview_loading.png` | Écran de chargement natif |
| `preview_game.png` | Écran en jeu et contrôles tactiles |
| `preview_compare_garud.png` | Comparaison côte à côte Garud / LuaCraft |

## APK et état du projet

Un APK de débogage **arm64-v8a** est disponible :
`dist/LuantiPlus-5.18.1-arm64-v8a-debug.apk` (35,9 Mo, 35 878 450 octets).
Il contient le menu natif fonctionnel (pont LuaCraft inclus), le menu pause
et l'écran de chargement en C++.

- Lien de téléchargement (temporaire) : <https://gofile.io/d/05jkaNWx>
- Empreinte SHA-256 :
  `2b0a7eebc70ee9efbeba91c97f3cf5e54b7d6a1be7ad025a88675789c4153dd5`
- Signé avec le certificat de débogage Android (schémas v1 et v2, vérifiés
  avec `apksigner`). Android demandera d'autoriser l'installation depuis une
  source inconnue.
- Paquet `org.luantiplus.client`, nom `LuaCraft`, version 5.18.1
  (versionCode 5180104), minSdk 21, targetSdk 36, `testOnly` absent.
- Une seule architecture : arm64-v8a (téléphones Android 64 bits récents).

Vérifications effectuées :

- Compilation Gradle complète (`:app:assembleDebug`, Gradle 9.4.1,
  AGP 9.2.1, NDK 30.0.16248370, CMake 3.31.6) : réussie.
- `zipalign` 16 Ko OK, signature v1 et v2 OK, `testOnly` absent,
  `versionCode 5180104` confirmé avec `aapt2`.
- Contenu de l'APK contrôlé : `lib/arm64-v8a/libc++_shared.so`,
  `lib/arm64-v8a/libluanti.so` (symboles `GUILuantiPlusMenu` présents),
  `assets/assets.zip` avec les six `lp_shot_1..6.jpg`, les textures `lp_*`
  et le menu Lua à jour.
- Syntaxe Lua vérifiée avec `luac` sur `luacraft_bridge.lua` et `init.lua`.
- Pont Lua testé avec des mocks (Lua 5.1.5) : `online_list`, `online_favorite`,
  `local_list`, `local_create`, `local_delete`, `local_play`, `online_join`,
  `content_list` pour games/mods/txps renvoient le JSON attendu et mettent à
  jour `gamedata` / `core.start()`.
- Le menu principal Lua complet (avec le pont) se charge dans le simulateur
  de menupath (`/tmp/runsim.sh`, formspec de 6738 octets, sans erreur).
- Maquette `tools/ui-preview/` ouverte dans un navigateur : captures 1440 px
  des 5 sections du menu natif, du fondu, du menu pause, de l'écran de
  chargement et du mode jeu, aucune erreur JavaScript ni image cassée.

**Pas encore vérifié :**

- L'APK n'a pas été installé ni lancé sur un appareil ou un émulateur Android.
- Les écrans fonctionnels (listes, champs texte, actions, dialogues) et le pont
  `luacraft_call` n'ont pas été exécutés dans le vrai moteur sur Android : ni
  compilation, ni test Lua mocké ne remplacent un essai sur téléphone. Le
  rendu, le défilement tactile, le clavier Android et les appels réels
  (serveurs, mondes, paquets) restent à valider sur téléphone.
- La maquette HTML montre l'ancienne version statique à 5 sections ; elle
  n'est pas encore mise à jour pour les nouveaux écrans dynamiques.
- Les correctifs de cette version (12 fonds couleur, rotation, spinner de
  démarrage, style des réglages et de ContentDB, taille des textes, liste des
  serveurs, taille des boutons tactiles) n'ont pas été vus sur téléphone.

## Attribution Garud Client

Les contrôles tactiles reprennent la disposition, les formules et le
comportement de Garud Client (Astra0081X, projet sous LGPL-3.0+), à partir de
`src/gui/touchscreengui.cpp` et de ses textures. Les textures tactiles
`textures/base/pack/lp_t_*.png` sont adaptées de Garud Client / MultiCraft
(textures de Zughy et de l'équipe MultiCraft Development, CC BY-SA 4.0, voir
`.research/garud/LICENSE.txt`). Aucun module de triche de Garud n'est repris.

## Compiler l'APK Android

Prérequis : JDK, Android SDK, outils `gettext`, connexion Internet (le NDK est
téléchargé automatiquement). Voir `doc/android.md`.

```bash
cd android
./gradlew assembleDebug
```

L'APK est produit dans `android/app/build/outputs/apk/debug/`. Pour une version
de release signée, voir `doc/android.md` (section Build).

## Fichiers modifiés

| Fichier | Rôle |
| --- | --- |
| `src/gui/guiLuantiPlusMenu.h`, `.cpp` | Menu principal natif C++ fonctionnel (5 écrans, listes, champs, actions, dialogues) |
| `src/gui/guiEngine.h`, `.cpp` | Affichage du menu natif, pont `luacraftCall`, entrée texte Android |
| `src/script/cpp_api/s_mainmenu.h`, `.cpp` | `ScriptApiMainMenu::luacraftCall()` (appel Lua `luacraft_call`) |
| `builtin/mainmenu/luacraft_bridge.lua` | Pont JSON C++ vers les données et actions Lua du menu |
| `src/gui/CMakeLists.txt` | Compilation de `guiLuantiPlusMenu.cpp` |
| `src/client/renderingengine.h`, `.cpp` | Écran de chargement natif (zoom, marque, étape, crédit) |
| `src/client/game_formspec.cpp` | Menu pause monochrome natif |
| `src/defaultsettings.cpp` | `luantiplus_native_menu=true` |
| `textures/base/pack/lp_shot_1..6.jpg` | Captures de fond monochromes (Wikimedia Commons) |
| `textures/base/pack/lp_title*.png` | Textures de titre du menu |
| `builtin/mainmenu/luantiplus_theme.lua` | Palette monochrome, styles 9-slice, géométrie du menu |
| `builtin/mainmenu/game_theme.lua`, `common.lua` | Couleurs monochromes du thème de jeu et des dialogues |
| `builtin/fstk/tabview.lua`, `buttonbar.lua` | Barre latérale, barre de jeux et routage des onglets |
| `builtin/mainmenu/init.lua` | Constantes du panneau, ordre des onglets, mode barre latérale |
| `builtin/mainmenu/tab_online.lua` | Écran Join Game |
| `builtin/mainmenu/tab_local.lua` | Écran Start Game |
| `builtin/mainmenu/tab_content.lua` | Écran Content |
| `builtin/mainmenu/tab_about.lua` | Écran About |
| `src/gui/touchscreenlayout.h`, `.cpp` | Disposition tactile Garud, échelles `scale_x/scale_y`, icônes `lp_t_*` |
| `src/gui/touchcontrols.h`, `.cpp` | Boutons, joystick, tap/maintien, répétition, overflow |
| `src/defaultsettings.cpp` | `touch_long_tap_delay=500`, `fixed_virtual_joystick=true` |
| `textures/base/pack/lp_*`, `lp_t_*` | Textures du menu et des contrôles |
| `android/app/build.gradle`, `AndroidManifest.xml`, `GameActivity.java` | Identité LuaCraft et FileProvider |
| `android/app/src/main/java/net/minetest/minetest/MainActivity.java` | Réextraction des assets à chaque mise à jour de l'APK |
| `android/build.gradle` | `versionBuild=4` (versionCode 5180104) |
| `android/app/src/main/res/...` | Nom de l'application, icônes, écran de démarrage |
| `tools/ui-preview/` | Maquette HTML (menu natif, pause, chargement, overlay tactile, comparaison) |

## Documentation Luanti

La documentation d'origine reste valable : `doc/`, `doc/android.md`,
`doc/menu_lua_api.md`, `doc/lua_api.md`, et le site
<https://docs.luanti.org/>.
