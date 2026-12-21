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
s'affiche par-dessus le menu Lua classique. Le bouton **Settings** ouvre le
dialogue de réglages classique par-dessus le menu natif, qui reste en
arrière-plan et revient à la fermeture. Le bouton **Open classic menu
(temporary)** (écrans Home et About) rend la main au menu classique complet.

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
- **About & Credits** : crédits des 65 captures Wikimedia Commons (deux
  colonnes) et mention du téléchargement à la demande.
- **Réglages et ContentDB** : mêmes cadre et style que le menu natif
  (`lp_theme.dialog_body` : capture de fond en couleur, voile sombre, boutons
  et champs monochromes arrondis, pages de réglages en boutons blancs/gris,
  catégories ContentDB, champ de recherche arrondi, boutons de pagination
  stylés, cartes de paquets arrondies, onglets et fond de fiche paquet).
  Les **réglages en jeu** utilisent le même thème (`pause_menu/init.lua`
  charge `luantiplus_theme.lua`, `dlg_settings.lua` accepte
  `INIT == "pause_menu"`).
- **Dialogues par-dessus le menu natif** : quand Settings, ContentDB, une
  fiche de paquet ou un message d'erreur s'ouvre, le menu natif reste vivant
  mais caché et le dialogue classique s'affiche ; à la fermeture, le menu
  natif revient avec ses données actualisées et son animation. Plus de retour
  à l'ancien menu en sortant de Settings ou de ContentDB.
- Dialogues encore classiques : renommage, configuration de monde avancée,
  installation de paquets.

#### Animations du menu natif

- Fondu croisé de l'image de fond (420 ms) à chaque changement de section,
  de nouvelle capture ou au retour d'un dialogue.
- Barre blanche du titre actif qui glisse (240 ms) et voile local sur la zone
  de contenu qui s'éclaircit (260 ms), sans plein écran noir.
- Le menu pause et l'écran de chargement gardent leurs propres animations.

- Style monochrome pour l'interface : noir, blanc, gris (`#050505`, `#FFFFFF`,
  `#9A9A9A`, `#B8B8B8`, `#1E1E1E`), bouton principal blanc `#F2F2F2` à texte
  noir.
- Fond : **65 captures de jeu en couleur** (Wikimedia Commons) gérées par
  `LPShots` (`src/gui/lpShots.cpp`, liste dans
  `textures/base/pack/luantiplus_shots.json`). 12 sont incluses dans l'APK ;
  53 sont téléchargées dynamiquement (HTTPFetch/curl) seulement quand elles
  sont affichées, avec cache disque `path_cache/lp_shots` limité à 10 fichiers
  (suppression des plus anciens). Tant qu'une image distante n'est pas prête,
  une capture locale sert de repli (pas de trou). Zoom lent (24 s, échelle
  1,12 à 1,24) en boucle, voile léger. L'image change à chaque changement de
  section et toutes les 20 s, jamais deux fois de suite la même. Crédit de
  l'image affichée en pied de menu.
- Textes agrandis d'environ 15 % par rapport à la version précédente, champs
  texte et lignes de liste compris.
- Titres des sections poussés à gauche, chacun indépendant, sans grand
  rectangle de fond ; barre blanche sur le titre actif ; contenu à droite.
- Changement de section instantané (plus de clignotement sombre sur tout
  l'écran) ; seul l'ouverture du menu a un léger fondu.
- Boutons **Settings** et **Open classic menu (temporary)** en bas à gauche.
- Échap revient à Home.

#### Crédits des captures d'écran

Le jeu propose 65 captures : 12 sont incluses dans l'APK
(`textures/base/pack/lp_shot_1..12.jpg`, redimensionnées à 1600 px de large
sans recadrage) et 53 sont des liens Wikimedia Commons (miniatures 1280 px)
téléchargés uniquement quand l'image est affichée. Le cache est limité à
10 fichiers (les plus anciens sont supprimés) ; aucune image distante n'est
téléchargée au démarrage. Les images gardent leurs couleurs d'origine et
restent sous leur licence (CC BY-SA 3.0, CC BY-SA 4.0, CC BY 3.0 ou GPLv3).

| Capture | Œuvre | Auteur | Licence | Source |
| --- | --- | --- | --- | --- |
| `lp_shot_1.jpg` | Minetest Game 5.1.0 | Perttu Ahola; Minetest developers | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest_Game_Version_5.1.0.jpg> |
| `lp_shot_2.jpg` | Minetest 5.3.0 with default textures | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest-5.3.0-texture-default.jpg> |
| `lp_shot_3.jpg` | Minetest 5.2.0, screenshot 1 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot1.png> |
| `lp_shot_4.jpg` | Minetest 5.2.0, screenshot 4 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot4.png> |
| `lp_shot_5.jpg` | Minetest 0.5.5, Exile game | Dokimi, Mantar et al. | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest0.5.5%E2%80%93Game-Exile,A_shelter.jpeg> |
| `lp_shot_6.jpg` | Minetest 5.2.0, screenshot 2 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot2.png> |
| `lp_shot_7.jpg` | Minetest 5.2.0, screenshot 3 | AirSThib | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_-_Screenshot3.png> |
| `lp_shot_8.jpg` | Minetest screenshot | Perttu Ahola, Vanessa Ezekowitz et al. | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest_screenshot.png> |
| `lp_shot_9.jpg` | Minetest screenshot 2 | Kotolegokot | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Minetest_screenshot_2.png> |
| `lp_shot_10.jpg` | Minetest screenshot Sans titre2 | cisoun | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File:Minetest_screenshot_Sans_titre2.jpg> |
| `lp_shot_11.jpg` | Nodecore (Minetest), screenshot | Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Nodecore_(Minetest)_Screenshot_20230121_125928.png> |
| `lp_shot_12.jpg` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File:Development_test_Minetest_5.6.1_Screenshot_20230103_181657.png> |
| `remote 13` | Minetest 5.3.0, animals | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AMinetest-5.3.0-animals.jpg> |
| `remote 14` | Minetest 5.3.0, caverealms mod | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AMinetest-5.3.0-caverealms-mod.jpg> |
| `remote 15` | Minetest 5.3.0, dry green jungle biomes | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AMinetest-5.3.0-dry-green-jungle-biomes.jpg> |
| `remote 16` | Minetest 5.3.0, home decor mod | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AMinetest-5.3.0-home-decor-mod.jpg> |
| `remote 17` | Minetest 5.3.0, snow ice biomes | SoylentCow | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AMinetest-5.3.0-snow-ice-biomes.jpg> |
| `remote 18` | Luanti 5.12, VoxeLibre | Antimundo | GPLv3 | <https://commons.wikimedia.org/wiki/File%3ALuanti-5.12-voxelibre-valley.png> |
| `remote 19` | Luanti 5.12, VoxeLibre | Antimundo | GPLv3 | <https://commons.wikimedia.org/wiki/File%3ALuanti-5.12-voxelibre-world.png> |
| `remote 20` | Luanti 5.15, Mineclonia multiplayer | Antimundo | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3ALuanti-5.15-mineclonia-multiplayer.jpg> |
| `remote 21` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_132732.png> |
| `remote 22` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_132756.png> |
| `remote 23` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_132858.png> |
| `remote 24` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_135020.png> |
| `remote 25` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_135130.png> |
| `remote 26` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_135205.png> |
| `remote 27` | QiskitBlocks mod (Minetest) | QiskitBlocks mod: JavaFXpert / James Weaver; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3AQiskitBlocks_Minetest_5.6.1_screenshot_20230205_135248.png> |
| `remote 28` | The secret story of spacetravel (Minetest) | Spacetravel mod; screenshot PantheraLeo1359531 | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AThe_secret_story_of_spacetravel_%28Minetest%29_20230118_174254.png> |
| `remote 29` | The secret story of spacetravel (Minetest) | Spacetravel mod; screenshot PantheraLeo1359531 | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AThe_secret_story_of_spacetravel_%28Minetest%29_20230118_174317.png> |
| `remote 30` | The secret story of spacetravel (Minetest) | Spacetravel mod; screenshot PantheraLeo1359531 | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AThe_secret_story_of_spacetravel_%28Minetest%29_20230118_174328.png> |
| `remote 31` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_2023.01.27_-_18.05.42.11.png> |
| `remote 32` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_2023.01.27_-_18.06.16.99.png> |
| `remote 33` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_2023.01.27_-_18.07.12.35.png> |
| `remote 34` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_2023.01.27_-_18.07.37.10.png> |
| `remote 35` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_2023.01.27_-_18.08.45.31.png> |
| `remote 36` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_2023.01.27_-_18.09.03.75.png> |
| `remote 37` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_20230127_180524.png> |
| `remote 38` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_20230127_180624.png> |
| `remote 39` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_20230127_180820.png> |
| `remote 40` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_20230127_181157.png> |
| `remote 41` | Glitch mod (Minetest) | Glitch mod: Wuzzy; screenshot PantheraLeo1359531 | CC BY 4.0 | <https://commons.wikimedia.org/wiki/File%3AGlitch_by_Wuzzy_%28Minetest%29_20230127_181255.png> |
| `remote 42` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ABl%C3%B6cke_aus_Development_test_Minetest_Screenshot_20230103_194243.png> |
| `remote 43` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_Chest_of_everything_inventory_Minetest_5.6.1_Screenshot_20230103_181809.png> |
| `remote 44` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_Chest_of_everything_inventory_Minetest_5.6.1_Screenshot_20230103_181930.png> |
| `remote 45` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_Chest_of_everything_inventory_Minetest_5.6.1_Screenshot_20230103_181950.png> |
| `remote 46` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_Chest_of_everything_inventory_Minetest_5.6.1_Screenshot_20230103_182013.png> |
| `remote 47` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_Lavablock_Minetest_5.6.1_Screenshot_20230103_182336.png> |
| `remote 48` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_Weltkarte_Minetest_5.6.1_Screenshot_20230103_182557.png> |
| `remote 49` | Development test Minetest 5.6.1 | Minetest Team; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ADevelopment_test_flat_world_Minetest_5.6.1_Screenshot_20230103_182922.png> |
| `remote 50` | NodeCore 026584eb99 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodeCore_%28Minetest%29_026584eb99.jpg> |
| `remote 51` | NodeCore 1eabfa6b98 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodeCore_%28Minetest%29_1eabfa6b98.jpg> |
| `remote 52` | NodeCore 6b28be927c | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodeCore_%28Minetest%29_6b28be927c.jpg> |
| `remote 53` | NodeCore Cb9a5c6097 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodeCore_%28Minetest%29_Cb9a5c6097.jpg> |
| `remote 54` | NodeCore Cc93de8c37 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodeCore_%28Minetest%29_Cc93de8c37.jpg> |
| `remote 55` | NodeCore E73885de98 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodeCore_%28Minetest%29_E73885de98.jpg> |
| `remote 56` | NodeCore 20230121 12 58 33 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodecore_%28Minetest%29_20230121_12_58_33.png> |
| `remote 57` | NodeCore 20230121 12 58 38-Greenshot | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodecore_%28Minetest%29_20230121_12_58_38-Greenshot.png> |
| `remote 58` | NodeCore 20230121 12 58 42-Greenshot | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodecore_%28Minetest%29_20230121_12_58_42-Greenshot.png> |
| `remote 59` | NodeCore 20230121 12 58 47-Greenshot | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodecore_%28Minetest%29_20230121_12_58_47-Greenshot.png> |
| `remote 60` | NodeCore Screenshot 20230121 130107 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodecore_%28Minetest%29_Screenshot_20230121_130107.png> |
| `remote 61` | NodeCore Screenshot 20230121 130317 | NodeCore mod: Aaron Suen; screenshot PantheraLeo1359531 | CC BY-SA 3.0 | <https://commons.wikimedia.org/wiki/File%3ANodecore_%28Minetest%29_Screenshot_20230121_130317.png> |
| `remote 62` | Letters mod (Minetest) | Mattruffoni | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3AAntroLetters.png> |
| `remote 63` | Letters mod (Minetest) | Mattruffoni | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3ACuttableMaterials.png> |
| `remote 64` | Letters mod (Minetest) | Mattruffoni | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3ALetterWritten.png> |
| `remote 65` | Letters mod (Minetest) | Mattruffoni | CC BY-SA 4.0 | <https://commons.wikimedia.org/wiki/File%3ALibroTitoloautoreMinetest.png> |

Les crédits sont affichés à l'écran : écran About & Credits, écran de
chargement (bas gauche) et pied du menu (titre, auteur, licence, source de
l'image affichée).

### Écran de chargement natif (C++)

`RenderingEngine::draw_load_screen` (`src/client/renderingengine.cpp`) est
réécrit :

- image de fond en couleur choisie parmi les 65 captures `LPShots` (index de
  départ `lp_bg_index`), changée toutes les 6 s pendant le chargement (jamais
  deux fois de suite la même), téléchargée à la demande avec repli local et
  cache 10 fichiers, zoom lent puis dézoom lent en boucle (24 s), voile léger
  et dégradés en haut et en bas ;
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

`GameFormSpec::showPauseMenu()` (`src/client/game_formspec.cpp`) ouvre
`GUILuaCraftPauseMenu` (`src/gui/guiLuaCraftPause.h/.cpp`), un menu modal
natif qui met le jeu en pause (`pausesGame() = true`), sans formspec :

- dégradé noir transparent en fond uniquement : alpha ~228 sous les textes à
  gauche, ~118 sur la partie droite vide (aucune image, aucune carte, aucune
  info de jeu) ;
- textes à gauche comme dans le menu : marque **LUACRAFT**, titre « Game
  paused », mode (Singleplayer / Hosting server / Remote server), puis
  **Continue** (blanc), **Change Password** (si serveur), **Settings**,
  **Exit to Menu**, **Exit to OS** ;
- animation d'arrivée en cascade : voile et en-tête en fondu (200 ms), puis
  chaque action glisse depuis la gauche avec fondu (décalage 55 ms, 320 ms
  par action) ;
- version en pied de page ; Échap ou **Continue** reprend la partie ;
- **Settings** ouvre les réglages en jeu (thème LuaCraft) par-dessus le menu
  pause ; **Change Password** ouvre le dialogue de mot de passe par-dessus.

### Double-clic sur Saut = mode vol

`doubletap_jump` est maintenant activé par défaut (`src/defaultsettings.cpp`,
`builtin/settingtypes.txt`) : double-cliquer (double-taper) sur le bouton
Saut active ou coupe le mode vol en jeu. Le réglage reste désactivable dans
les paramètres.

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
- Écran de démarrage : fond noir uni `#050505` (`bg.xml`), logo détouré
  `drawable-nodpi/splash_logo.png` (recadré depuis `background.png`, sans
  déformation) affiché en `ImageView` `fitCenter` à 190 dp de large dans un
  `LinearLayout` centré, puis **spinner blanc** 44 dp en dessous (plus jamais
  par-dessus le logo), voir `activity_main.xml` et `styles.xml`.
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
`dist/LuantiPlus-5.18.1-arm64-v8a-debug.apk` (35,9 Mo, 35 909 280 octets).
Il contient le menu natif fonctionnel (pont LuaCraft inclus), les dialogues
classiques affichés par-dessus le menu natif, les 65 captures (12 incluses,
53 téléchargées à la demande), le menu pause natif et l'écran de chargement
en C++.

- Lien de téléchargement (temporaire) : <https://gofile.io/d/WcWEBnwc>
- Empreinte SHA-256 :
  `28b1cdf9a14a8295f9a84d6a20e9771006a5e13ebadc839df159031062b2ab09`
- Signé avec le certificat de débogage Android (schémas v1 et v2, vérifiés
  avec `apksigner`). Android demandera d'autoriser l'installation depuis une
  source inconnue.
- Paquet `org.luantiplus.client`, nom `LuaCraft`, version 5.18.1
  (versionCode 5180104), minSdk 21, targetSdk 36, `testOnly` absent.
- Une seule architecture : arm64-v8a (téléphones Android 64 bits récents).

Vérifications effectuées :

- Compilation Gradle complète (`:app:assembleDebug`, Gradle 9.4.1,
  AGP 9.2.1, NDK 30.0.16248370, CMake 3.31.6) : réussie.
- `zipalign` OK, signature v1 et v2 OK (`apksigner verify`), `testOnly`
  absent, `versionCode 5180104`, paquet `org.luantiplus.client`, label
  `LuaCraft` confirmés avec `aapt2`.
- Contenu de l'APK contrôlé : `assets/assets.zip` avec les 12
  `lp_shot_1..12.jpg`, `luantiplus_shots.json` (65 entrées),
  `splash_logo.png` (drawable-nodpi), le layout `activity_main.xml` et les
  Lua à jour (`luacraft_bridge.lua` avec `ui_state` et `open_settings`,
  `luantiplus_theme.lua`, `dlg_settings.lua`, `dlg_contentdb.lua`,
  `dlg_package.lua`, `pause_menu/init.lua`, `tab_about.lua`).
- Syntaxe Lua vérifiée avec `luac` sur tous les fichiers Lua modifiés.
- Pont Lua testé avec des mocks (Lua 5.1.5) : les actions existantes
  (`online_list`, `local_list`, `content_list`, `open_classic`...), plus
  `open_settings` (cache `tv_main`, affiche le dialogue) et `ui_state`
  (retourne `dialog = "settings_dialog"` puis `""`, `overridden = true` en
  cas d'erreur).

**Pas encore vérifié :**

- L'APK n'a pas été installé ni lancé sur un appareil ou un émulateur Android.
- Les écrans fonctionnels (listes, champs texte, actions, dialogues) et le pont
  `luacraft_call` n'ont pas été exécutés dans le vrai moteur sur Android : ni
  compilation, ni test Lua mocké ne remplacent un essai sur téléphone. Le
  rendu, le défilement tactile, le clavier Android et les appels réels
  (serveurs, mondes, paquets) restent à valider sur téléphone.
- La maquette HTML montre l'ancienne version statique à 5 sections ; elle
  n'est pas encore mise à jour pour les nouveaux écrans dynamiques.
- Cette version (dialogues par-dessus le menu natif, animations, réglages
  in-game et ContentDB redessinés, 65 captures dynamiques, menu pause natif,
  double-clic Saut = vol, splash Android corrigé) n'a pas été vue sur
  téléphone : le rendu, la bascule menu natif/dialogue, le téléchargement
  HTTP des captures, le cache de 10 fichiers, le menu pause en jeu et le
  splash restent à valider sur appareil.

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
| `src/client/game_formspec.cpp` | Ouverture du menu pause natif, réglages en jeu |
| `android/app/src/main/res/drawable-nodpi/splash_logo.png` | Logo de l'écran de démarrage (sans étirement) |
| `src/defaultsettings.cpp` | `luantiplus_native_menu=true` |
| `src/gui/lpShots.h`, `.cpp` | Gestion des 65 captures : chargement dynamique, cache 10 fichiers, crédits |
| `textures/base/pack/luantiplus_shots.json` | Liste des 65 captures (12 locales + 53 distantes) et crédits |
| `src/gui/guiLuaCraftPause.h`, `.cpp` | Menu pause natif (textes à gauche, dégradé, animation) |
| `textures/base/pack/lp_shot_1..12.jpg` | Captures de fond en couleur incluses dans l'APK (Wikimedia Commons) |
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
