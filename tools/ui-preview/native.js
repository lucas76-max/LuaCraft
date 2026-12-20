/* LuaCraft — aperçu du prototype natif C++
 * Reproduit l'écran d'accueil natif (GUILuantiPlusMenu), le menu pause natif
 * (GameFormSpec::showPauseMenu) et l'écran de chargement natif
 * (RenderingEngine::draw_load_screen) avec les mêmes coordonnées, tailles,
 * textes et couleurs que le code C++ du client.
 */
(function () {
	'use strict';

	var PACK = '../../textures/base/pack/';
	var FONT = '"Inter", "Roboto", "Segoe UI", system-ui, -apple-system, sans-serif';

	var BGS = [
		{ file: 'lp_shot_1.jpg', title: 'Minetest Game 5.1.0', credit: 'Perttu Ahola / Minetest developers - CC BY-SA 3.0 - Wikimedia Commons' },
		{ file: 'lp_shot_2.jpg', title: 'Minetest 5.3.0 with default textures', credit: 'SoylentCow - CC BY-SA 4.0 - Wikimedia Commons' },
		{ file: 'lp_shot_3.jpg', title: 'Minetest 5.2.0, screenshot 1', credit: 'AirSThib - CC BY-SA 4.0 - Wikimedia Commons' },
		{ file: 'lp_shot_4.jpg', title: 'Minetest 5.2.0, screenshot 4', credit: 'AirSThib - CC BY-SA 4.0 - Wikimedia Commons' },
		{ file: 'lp_shot_5.jpg', title: 'Minetest 0.5.5, Exile game', credit: 'Dokimi, Mantar et al. - CC BY-SA 3.0 - Wikimedia Commons' },
		{ file: 'lp_shot_6.jpg', title: 'Minetest 5.2.0, screenshot 2', credit: 'AirSThib - CC BY-SA 4.0 - Wikimedia Commons' }
	];

	var CREDIT_LINES = [
		'Minetest Game 5.1.0 - Perttu Ahola; Minetest developers - CC BY-SA 3.0 - Wikimedia Commons',
		'Minetest 5.3.0 with default textures - SoylentCow - CC BY-SA 4.0 - Wikimedia Commons',
		'Minetest 5.2.0, screenshot 1 - AirSThib - CC BY-SA 4.0 - Wikimedia Commons',
		'Minetest 5.2.0, screenshot 4 - AirSThib - CC BY-SA 4.0 - Wikimedia Commons',
		'Minetest 0.5.5, Exile game - Dokimi, Mantar et al. - CC BY-SA 3.0 - Wikimedia Commons',
		'Minetest 5.2.0, screenshot 2 - AirSThib - CC BY-SA 4.0 - Wikimedia Commons'
	];

	// Mêmes textes que la table `sections()` de src/gui/guiLuantiPlusMenu.cpp.
	var SECTIONS = [
		{
			title: 'Home', heading: 'LuaCraft', subtitle: 'Android client for Luanti 5.18.1',
			card1Title: 'A new native interface',
			card1: [
				'This main menu is drawn by the engine in C++, not by Lua formspecs.',
				'Monochrome theme, background screenshots and smooth fade transitions.',
				'The game, mods and in-game formspecs still use Lua.'
			],
			card2Title: 'Prototype',
			card2: [
				'This is the first native screen of the new interface.',
				'The other screens are migrated one by one.',
				'Use the button below to reach all current features in the classic menu.'
			]
		},
		{
			title: 'Multiplayer', heading: 'Multiplayer', subtitle: 'Join public servers or connect directly by address.',
			card1Title: 'Server browser',
			card1: [
				'Favorites, public and incompatible server lists.',
				'Ping, players, game and mods icons.',
				'Search filters and server description.'
			],
			card2Title: 'Direct connect',
			card2: [
				'Server address, port, player name and password.',
				'Login or register on the server.',
				'Open the server website and player list.'
			]
		},
		{
			title: 'Solo & Hosting', heading: 'Solo & Hosting', subtitle: 'Pick a world, adjust options and start or host a game.',
			card1Title: 'Worlds',
			card1: [
				'List of your local worlds.',
				'Delete a world, select mods or create a new world.',
				'Creative mode, damage and host server options.'
			],
			card2Title: 'Play or host',
			card2: [
				'Start a solo game or host a server.',
				'Choose the game with the game bar.',
				'Name and port settings when hosting.'
			]
		},
		{
			title: 'Content & Mods', heading: 'Content & Mods', subtitle: 'Install games, mods and texture packs.',
			card1Title: 'Installed content',
			card1: [
				'Games, mods and texture packs.',
				'Details, screenshot and dependencies.',
				'Enable, reorder, rename, update or uninstall.'
			],
			card2Title: 'ContentDB',
			card2: [
				'Browse online content.',
				'Install games, mods and texture packs from ContentDB.'
			]
		},
		{
			title: 'About & Credits', heading: 'About & Credits', subtitle: 'Android client based on Luanti 5.18.1.',
			credits: true
		}
	];

	var state = { section: 0, bg: 0 };

	function toast(message) {
		var t = document.getElementById('toast');
		if (!t) return;
		t.textContent = message;
		t.classList.add('show');
		clearTimeout(toast._t);
		toast._t = setTimeout(function () { t.classList.remove('show'); }, 1900);
	}

	function measure(text, px, weight) {
		var c = measure.canvas || (measure.canvas = document.createElement('canvas'));
		var ctx = c.getContext('2d');
		ctx.font = (weight || 700) + ' ' + px + 'px ' + FONT;
		return ctx.measureText(text).width;
	}

	function mk(parent, tag, cls, styles) {
		var el = document.createElement(tag);
		if (cls) el.className = cls;
		if (styles) {
			Object.keys(styles).forEach(function (k) { el.style[k] = styles[k]; });
		}
		parent.appendChild(el);
		return el;
	}

	// ---------------------------------------------------------------------
	// Menu principal natif (GUILuantiPlusMenu)
	// ---------------------------------------------------------------------
	function renderMenu(fade) {
		var stage = document.getElementById('menuStage');
		if (!stage) return;
		var width = stage.clientWidth || 1280;
		var height = stage.clientHeight || 806;
		var u = Math.min(width / 18.4, height / 10.3);
		var ox = 0;
		var oy = Math.max(0, (height - 10.3 * u) / 2);
		var base = u * 0.30;
		var bgInfo = BGS[((state.bg % BGS.length) + BGS.length) % BGS.length];

		function X(v) { return ox + v * u; }
		function Y(v) { return oy + v * u; }
		function P(v) { return v * u; }
		function px(v) { return v.toFixed(2) + 'px'; }

		stage.innerHTML = '';
		var root = document.createElement('div');
		root.className = 'native-menu';
		stage.appendChild(root);

		// Fond photo avec zoom lent (24 s, 1.12 -> 1.24), puis voiles sombres.
		var bg = mk(root, 'img', 'native-bg', {});
		bg.src = PACK + bgInfo.file;
		bg.alt = '';
		bg.draggable = false;
		mk(root, 'div', 'native-veil');
		mk(root, 'div', 'native-veil-left', { width: px(4.3 * u) });

		function label(text, x, y, mult, weight, color, shadow, maxw) {
			var el = mk(root, 'div', 'native-label', {
				left: px(X(x)), top: px(Y(y)),
				fontSize: px(base * mult),
				fontWeight: weight >= 700 ? '800' : '500',
				color: color
			});
			if (shadow) el.style.textShadow = '0 ' + Math.max(1, Math.round(base * 0.07)) + 'px ' +
				Math.max(2, Math.round(base * 0.14)) + 'px rgba(0,0,0,0.75)';
			if (maxw) el.style.whiteSpace = 'normal';
			el.textContent = text;
			return el;
		}

		// Marque
		var logo = mk(root, 'img', 'native-label', {
			left: px(X(0.36)), top: px(Y(0.46)), width: px(P(0.74)), height: px(P(0.74))
		});
		logo.src = PACK + 'lp_logo.png';
		logo.alt = '';
		label('LuaCraft', 1.22, 0.42, 1.7, 800, '#FFFFFF', true);
		label('ANDROID CLIENT', 1.24, 1.00, 0.56, 800, '#B0B0B0', true);

		// Titres des sections : à gauche, indépendants, sans cadre.
		var tpx = base * 1.28;
		SECTIONS.forEach(function (sec, i) {
			var y = 2.10 + i * 0.96;
			var active = i === state.section;
			if (active) {
				mk(root, 'div', 'native-bar', {
					left: px(X(0.32)), top: px(Y(y + 0.14)),
					width: px(Math.max(2, P(0.055))), height: px(P(0.52))
				});
			}
			var btn = mk(root, 'button', 'native-title' + (active ? ' active' : ''), {
				left: px(X(0.30)), top: px(Y(y - 0.10)),
				height: px(P(0.70)), paddingLeft: px(P(0.20)),
				fontSize: px(tpx)
			});
			btn.type = 'button';
			btn.textContent = sec.title;
			btn.dataset.section = i;
			btn.addEventListener('click', function () {
				if (state.section === i) return;
				state.section = i;
				renderMenu(true);
			});
		});

		// Bouton Settings (ouvre le menu classique pour l'instant)
		var settings = mk(root, 'button', 'native-btn ghost', {
			left: px(X(0.44)), top: px(Y(8.78)), width: px(P(2.30)), height: px(P(0.66)),
			fontSize: px(base * 0.95),
			borderWidth: px(Math.max(2, 10 * u / 70)),
			borderImageSlice: '10 fill'
		});
		settings.type = 'button';
		settings.textContent = 'Settings';
		settings.addEventListener('click', function () {
			toast('Settings : ouvre le menu classique (provisoire)');
		});

		// Pied gauche
		label('LuaCraft 0.1  -  Luanti 5.18.1', 0.46, 9.66, 0.62, 500, '#8A8A8A', true);
		label('Background: ' + bgInfo.title, 0.46, 10.0, 0.56, 500, '#9E9E9E', true);

		// Contenu à droite
		var sec = SECTIONS[state.section] || SECTIONS[0];
		var cx = X(4.72);
		var cy = Y(0.42);
		var cw = width - cx - 0.45 * u;

		function absLabel(text, x, y, mult, weight, color, shadow) {
			var el = mk(root, 'div', 'native-label', {
				left: px(x), top: px(y),
				fontSize: px(base * mult),
				fontWeight: weight >= 700 ? '800' : '500',
				color: color
			});
			if (shadow) el.style.textShadow = '0 ' + Math.max(1, Math.round(base * 0.06)) + 'px ' +
				Math.max(2, Math.round(base * 0.12)) + 'px rgba(0,0,0,0.7)';
			el.textContent = text;
			return el;
		}

		absLabel(sec.heading, cx, cy + 0.12 * u, 2.0, 800, '#FFFFFF', true);
		absLabel(sec.subtitle, cx + 0.02 * u, cy + 0.84 * u, 0.84, 500, '#9A9A9A', true);
		mk(root, 'div', 'native-label', {
			left: px(cx), top: px(cy + 1.32 * u), width: px(cw),
			height: px(Math.max(1, 0.014 * u)), background: '#1E1E1E'
		});

		var cardY = cy + 1.54 * u;
		var cardH = 4.50 * u;
		var gap = 0.22 * u;

		function card(x, w, title, lines, small) {
			var c = mk(root, 'div', 'native-card', {
				left: px(x), top: px(cardY), width: px(w), height: px(cardH),
				borderWidth: px(Math.max(2, 16 * u / 70)),
				borderImageSlice: '16 fill'
			});
			var t = mk(c, 'div', 'native-label', {
				left: px(0.28 * u), top: px(0.22 * u),
				fontSize: px(base * 1.12), fontWeight: '800', color: '#FFFFFF',
				textShadow: '0 1px 3px rgba(0,0,0,0.7)'
			});
			t.textContent = title;
			var body = mk(c, 'div', 'native-label', {
				left: px(0.28 * u), top: px(0.92 * u), width: px(w - 0.56 * u),
				fontSize: px(base * (small ? 0.74 : 0.80)), fontWeight: '500',
				color: '#B8B8B8', whiteSpace: 'normal', lineHeight: '1.5'
			});
			if (small) body.style.top = px(0.88 * u);
			(lines || []).forEach(function (line) {
				var p = document.createElement('div');
				p.style.marginBottom = px(base * (small ? 0.10 : 0.16));
				p.textContent = line;
				body.appendChild(p);
			});
			return c;
		}

		if (sec.credits) {
			var lines = CREDIT_LINES.slice();
			var c = mk(root, 'div', 'native-card', {
				left: px(cx), top: px(cardY), width: px(cw), height: px(cardH),
				borderWidth: px(Math.max(2, 16 * u / 70)),
				borderImageSlice: '16 fill'
			});
			var t = mk(c, 'div', 'native-label', {
				left: px(0.28 * u), top: px(0.22 * u),
				fontSize: px(base * 1.12), fontWeight: '800', color: '#FFFFFF',
				textShadow: '0 1px 3px rgba(0,0,0,0.7)'
			});
			t.textContent = 'Background screenshots';
			var body = mk(c, 'div', 'native-label', {
				left: px(0.28 * u), top: px(0.88 * u), width: px(cw - 0.56 * u),
				fontSize: px(base * 0.74), fontWeight: '500', color: '#B8B8B8',
				whiteSpace: 'normal', lineHeight: '1.5'
			});
			lines.forEach(function (line) {
				var p = document.createElement('div');
				p.textContent = line;
				body.appendChild(p);
			});
			var notes = document.createElement('div');
			notes.style.marginTop = px(base * 0.5);
			notes.innerHTML = 'Images modified: grayscale, cropped, resized.<br>' +
				'LuaCraft is an unofficial project, not affiliated with the Luanti team.';
			body.appendChild(notes);
		} else {
			var w1 = (cw - gap) * 0.56;
			var w2 = cw - gap - w1;
			card(cx, w1, sec.card1Title, (sec.card1 || []).map(function (l) { return '- ' + l; }));
			if (sec.card2Title) card(cx + w1 + gap, w2, sec.card2Title,
				(sec.card2 || []).map(function (l) { return '- ' + l; }));
		}

		// Bouton principal : retour temporaire au menu classique Lua.
		var bpx = base * 0.95;
		var bw = Math.max(3.2 * u, measure('Open classic menu (temporary)', bpx, 800) + 0.9 * u);
		var classic = mk(root, 'button', 'native-btn', {
			left: px(cx), top: px(cy + 6.30 * u), width: px(bw), height: px(0.72 * u),
			fontSize: px(bpx),
			borderWidth: px(Math.max(2, 10 * u / 70)),
			borderImageSlice: '10 fill'
		});
		classic.type = 'button';
		classic.textContent = 'Open classic menu (temporary)';
		classic.addEventListener('click', function () {
			toast('Ouvre le menu classique Lua (provisoire)');
		});

		if (fade) {
			var f = mk(root, 'div', 'native-fade');
			f.addEventListener('animationend', function () { if (f.parentNode) f.parentNode.removeChild(f); });
		}
	}

	// ---------------------------------------------------------------------
	// Menu pause natif (GameFormSpec::showPauseMenu)
	// ---------------------------------------------------------------------
	function renderPause() {
		var root = document.getElementById('pauseRoot');
		if (!root) return;
		var host = document.getElementById('pauseStage');
		var W = host.clientWidth || 1280;
		var H = host.clientHeight || 720;
		var u = Math.min(W / 14.25, H / 7.275);
		var ox = (W - 14.25 * u) / 2;
		var oy = (H - 7.275 * u) / 2;
		var base = u * 0.30;

		function X(v) { return ox + v * u; }
		function Y(v) { return oy + v * u; }
		function P(v) { return v * u; }
		function px(v) { return v.toFixed(2) + 'px'; }

		root.innerHTML = '';

		function label(text, x, y, mult, weight, color, shadow, w, align) {
			var el = mk(root, 'div', 'native-label', {
				left: px(X(x)), top: px(Y(y)),
				fontSize: px(base * mult),
				fontWeight: weight >= 700 ? '800' : '500',
				color: color
			});
			if (w) {
				el.style.width = px(P(w));
				el.style.whiteSpace = 'normal';
				el.style.lineHeight = '1.35';
				if (align === 'center') el.style.textAlign = 'center';
			}
			if (shadow) el.style.textShadow = '0 1px 3px rgba(0,0,0,0.7)';
			el.textContent = text;
			return el;
		}

		// Colonne gauche
		label('LUACRAFT', 0.62, 0.55, 0.66, 800, '#9A9A9A', false);
		label('Game paused', 0.60, 0.86, 2.0, 800, '#FFFFFF', true);
		label('Singleplayer', 0.62, 1.56, 0.84, 500, '#9A9A9A', false);
		mk(root, 'div', 'native-label', {
			left: px(X(0.60)), top: px(Y(2.08)), width: px(P(4.20)),
			height: px(Math.max(1, P(0.014))), background: '#1E1E1E'
		});

		var buttons = [
			{ name: 'Continue', primary: true },
			{ name: 'Settings', primary: false },
			{ name: 'Exit to Menu', primary: false },
			{ name: 'Exit to OS', primary: false }
		];
		var by = 2.36;
		buttons.forEach(function (b) {
			var btn = mk(root, 'button', 'native-btn' + (b.primary ? '' : ' ghost'), {
				left: px(X(0.60)), top: px(Y(by)), width: px(P(4.20)), height: px(P(0.72)),
				fontSize: px(base * 0.95),
				borderWidth: px(Math.max(2, 10 * u / 70)),
				borderImageSlice: '10 fill'
			});
			btn.type = 'button';
			btn.textContent = b.name;
			btn.addEventListener('click', function () {
				if (b.name === 'Continue') {
					toast('Reprend la partie');
					window.lpPreview && window.lpPreview.setMode('game');
				} else {
					toast(b.name + ' (écran classique en attendant la migration)');
				}
			});
			by += 0.88;
		});
		label('LuaCraft 0.1  -  Luanti 5.18.1', 0.62, 6.88, 0.62, 500, '#666666', false);

		// Carte « Game info »
		var c1 = mk(root, 'div', 'native-card', {
			left: px(X(5.10)), top: px(Y(0.55)), width: px(P(8.55)), height: px(P(2.90)),
			borderWidth: px(Math.max(2, 16 * u / 70)), borderImageSlice: '16 fill'
		});
		label('Game info', 5.40, 0.78, 1.12, 800, '#FFFFFF', true);
		label('Mode: Singleplayer', 5.40, 1.24, 0.82, 500, '#B8B8B8', false);

		// Carte « Touch controls »
		var c2 = mk(root, 'div', 'native-card', {
			left: px(X(5.10)), top: px(Y(3.70)), width: px(P(8.55)), height: px(P(3.02)),
			borderWidth: px(Math.max(2, 16 * u / 70)), borderImageSlice: '16 fill'
		});
		label('Touch controls', 5.40, 3.93, 1.12, 800, '#FFFFFF', true);
		var controls = [
			'No menu open:',
			'- slide finger: look around',
			'- tap: place/punch/use (default)',
			'- long tap: dig/use (default)',
			'Menu/inventory open:',
			'- double tap (outside): -> close',
			'- touch stack, touch slot: -> move stack',
			'- touch&drag, tap 2nd finger: -> place single item to slot'
		].join('\n');
		label(controls, 5.40, 4.40, 0.78, 500, '#B8B8B8', false, 7.95);
	}

	// ---------------------------------------------------------------------
	// Écran de chargement natif (RenderingEngine::draw_load_screen)
	// ---------------------------------------------------------------------
	function renderLoading() {
		var img = document.getElementById('loadingBg');
		var credit = document.getElementById('loadingCredit');
		var bgInfo = BGS[((state.bg % BGS.length) + BGS.length) % BGS.length];
		if (img) img.src = PACK + bgInfo.file;
		if (credit) credit.textContent = bgInfo.credit;
	}

	window.lpNative = {
		render: function () { renderMenu(false); },
		setSection: function (i, fade) {
			var n = SECTIONS.length;
			state.section = ((i % n) + n) % n;
			renderMenu(fade !== false);
		},
		setTab: function (tab, subtab) {
			var map = { online: 1, local: 2, content: 3, about: 4 };
			if (map[tab] !== undefined) {
				state.section = map[tab];
				renderMenu(false);
			}
		},
		setBg: function (i) {
			state.bg = ((i % BGS.length) + BGS.length) % BGS.length;
			renderMenu(false);
			renderLoading();
		},
		onMode: function (mode) {
			if (mode === 'menu') renderMenu(false);
			else if (mode === 'pause') renderPause();
			else if (mode === 'loading') renderLoading();
		},
		renderPause: renderPause,
		renderLoading: renderLoading
	};

	if (window.ResizeObserver) {
		var pending = null;
		var ro = new ResizeObserver(function () {
			if (pending) cancelAnimationFrame(pending);
			pending = requestAnimationFrame(function () {
				var active = document.querySelector('.view.active');
				if (!active) return;
				if (active.id === 'menuView') renderMenu(false);
				else if (active.id === 'pauseView') renderPause();
			});
		});
		var pauseEl = document.getElementById('pauseStage');
		if (pauseEl) ro.observe(pauseEl);
	}
})();
