/* LuaCraft — aperçu monochrome
 * 1) Le menu est rendu directement depuis les formspecs générées par le code Lua
 *    du client (voir formspecs.js) : mêmes coordonnées, mêmes styles, mêmes textes.
 * 2) L'écran en jeu applique les rectangles exacts de Garud Client
 *    (TouchScreenGUI::getButtonRect) et son comportement (joystick digital 8 voies,
 *    tap/tenir, glissement hors bouton, répétition 1 s).
 */
(function () {
	'use strict';

	// ---------------------------------------------------------------------
	// Constantes et utilitaires
	// ---------------------------------------------------------------------
	var LP_W = 18.4;
	var LP_H = 10.3;
	var LP_CONTENT_X = 4.72;
	var LP_CONTENT_Y = 0.42;
	var PACK = '../../textures/base/pack/';

	var GAME_W = 1440;
	var GAME_H = 720;
	var GAME_BS = 74; // button_size sur une capture 1440×720 (densité × hud_scaling × 65)

	var FONT = '"Inter", "Roboto", "Segoe UI", system-ui, -apple-system, sans-serif';

	var state = {
		mode: 'menu',
		tab: 'online', // onglet par défaut du client : Multiplayer
		contentSubtab: 1,
		bg: 0,
		lastMenuKey: undefined
	};


	function $(sel, root) { return (root || document).querySelector(sel); }
	function $$(sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); }
	function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }

	function texUrl(t) {
		if (!t) return '';
		t = String(t).trim();
		if (t.indexOf('textures/base/pack/') === 0) return '../../' + t;
		if (t.indexOf('lp_') === 0 || t.indexOf('blank.png') === 0) return PACK + t;
		if (t.indexOf('assets/') === 0) return t;
		// captures de paquets (games/..., mods/..., textures/...) : l'aperçu
		// montre le visuel de remplacement monochrome
		return PACK + 'lp_no_screenshot.png';
	}

	function colorCss(value) {
		if (!value) return null;
		value = String(value).trim();
		if (value.charAt(0) === '#') {
			var hex = value.slice(1);
			if (hex.length === 8) {
				var r = parseInt(hex.slice(0, 2), 16);
				var g = parseInt(hex.slice(2, 4), 16);
				var b = parseInt(hex.slice(4, 6), 16);
				var a = parseInt(hex.slice(6, 8), 16) / 255;
				return 'rgba(' + r + ',' + g + ',' + b + ',' + a + ')';
			}
			if (hex.length === 6 || hex.length === 3) return value;
		}
		// couleurs nommées utilisées par les styles du moteur (red, green…)
		var named = { red: '#E6E6E6', green: '#F2F2F2', blue: '#EDEDED' };
		return named[value] || value;
	}

	function fontPx(spec, base, fallback) {
		if (spec == null || spec === '') return base * (fallback == null ? 1 : fallback);
		spec = String(spec).trim();
		if (spec.charAt(0) === '*') {
			var n = parseFloat(spec.slice(1));
			return base * (isNaN(n) ? 1 : n);
		}
		var px = parseFloat(spec);
		return isNaN(px) ? base * (fallback == null ? 1 : fallback) : px;
	}

	// ---------------------------------------------------------------------
	// Parseur de formspec (sous-ensemble utilisé par le menu LuaCraft)
	// ---------------------------------------------------------------------
	function splitArgs(raw) {
		var parts = [];
		var cur = '';
		for (var i = 0; i < raw.length; i++) {
			var c = raw.charAt(i);
			if (c === '\\' && i + 1 < raw.length) {
				var n = raw.charAt(i + 1);
				if (n === '\\' || n === '[' || n === ']' || n === ';' || n === ',' || n === '#') {
					cur += n;
					i++;
					continue;
				}
				if (n === 'n') { cur += '\n'; i++; continue; }
			}
			if (c === ';') { parts.push(cur); cur = ''; continue; }
			cur += c;
		}
		parts.push(cur);
		return parts;
	}

	function parseFormspec(src) {
		var out = [];
		var i = 0;
		var rx = /^([a-z0-9_]+)\[/;
		while (i < src.length) {
			// sauter les espaces / retours à la ligne entre deux éléments
			while (i < src.length && (src.charAt(i) === ' ' || src.charAt(i) === '\t' ||
					src.charAt(i) === '\n' || src.charAt(i) === '\r')) i++;
			var m = rx.exec(src.slice(i));
			if (!m) { i++; continue; }
			var name = m[1];
			i += m[0].length;
			var raw = '';
			while (i < src.length) {
				var c = src.charAt(i);
				if (c === '\\' && i + 1 < src.length) {
					raw += c + src.charAt(i + 1);
					i += 2;
					continue;
				}
				if (c === ']') { i++; break; }
				raw += c;
				i++;
			}
			out.push({ name: name, raw: raw, args: splitArgs(raw) });
		}
		return out;
	}

	function parseXY(s) {
		var p = String(s || '').split(',');
		return { x: parseFloat(p[0]) || 0, y: parseFloat(p[1]) || 0 };
	}

	function parseWH(s) {
		var p = String(s || '').split(',');
		return { w: parseFloat(p[0]) || 0, h: parseFloat(p[1]) || 0 };
	}

	function parsePropsAb(args) {
		var props = {};
		for (var i = 1; i < args.length; i++) {
			var part = args[i];
			var eq = part.indexOf('=');
			if (eq > 0) props[part.slice(0, eq).trim().toLowerCase()] = part.slice(eq + 1).trim();
		}
		return props;
	}

	// ---------------------------------------------------------------------
	// Toast
	// ---------------------------------------------------------------------
	var toastTimer = null;
	function showToast(message) {
		var t = $('#toast');
		if (!t) return;
		t.textContent = message;
		t.classList.add('show');
		clearTimeout(toastTimer);
		toastTimer = setTimeout(function () { t.classList.remove('show'); }, 1900);
	}
	// ---------------------------------------------------------------------
	// CONTRÔLES EN JEU : portage exact de TouchScreenGUI::getButtonRect()
	// ---------------------------------------------------------------------
	function garudButtonRects(W, H, bs) {
		return [
			{ id: 'exit', x: W / 2 - 2 * bs, y: 0, w: bs, h: bs, tex: 'lp_t_exit.png', label: 'Pause' },
			{ id: 'minimap', x: W / 2 - bs, y: 0, w: bs, h: bs, tex: 'lp_t_minimap.png', label: 'Minimap' },
			{ id: 'range', x: W / 2, y: 0, w: bs, h: bs, tex: 'lp_t_range.png', label: 'Portée de vue' },
			{ id: 'camera', x: W / 2 + bs, y: 0, w: bs, h: bs, tex: 'lp_t_camera.png', label: 'Caméra' },
			{ id: 'chat', x: W - 1.25 * bs, y: 0, w: 1.25 * bs, h: bs, tex: 'lp_t_chat.png', label: 'Chat' },
			{ id: 'overflow', x: W - 1.25 * bs, y: bs, w: 1.25 * bs, h: bs, tex: 'lp_t_tab.png', label: 'Contrôles' },
			{ id: 'drop', x: W - bs, y: H / 2 - 1.5 * bs, w: bs, h: bs, tex: 'lp_t_drop.png', label: 'Jeter' },
			{ id: 'aux1', x: W - 1.8 * bs, y: H - 4 * bs, w: 1.5 * bs, h: 1.5 * bs, tex: 'lp_t_aux1.png', label: 'Aux1 (A)' },
			{ id: 'jump', x: W - 3.37 * bs, y: H - 2.75 * bs, w: 1.5 * bs, h: 1.5 * bs, tex: 'lp_t_jump.png', label: 'Saut' },
			{ id: 'sneak', x: W - 3.38 * bs, y: H - 0.75 * bs, w: 1.68 * bs, h: 0.75 * bs, tex: 'lp_t_sneak.png', label: 'Accroupi' },
			{ id: 'inventory', x: W - 1.7 * bs, y: H - 1.5 * bs, w: 1.7 * bs, h: 1.5 * bs, tex: 'lp_t_inventory.png', label: 'Inventaire' }
		];
	}

	var OVERFLOW_ITEMS = [
		{ tex: 'lp_t_zoom.png', label: 'Zoom' },
		{ tex: 'lp_t_fly.png', label: 'Vol' },
		{ tex: 'lp_t_fast.png', label: 'Rapide' },
		{ tex: 'lp_t_noclip.png', label: 'Noclip' },
		{ tex: 'lp_t_debug.png', label: 'Debug' },
		{ tex: 'lp_t_chat_hide.png', label: 'Chat' }
	];

	function buildGameOverlay(host, layer, interactive) {
		var W = GAME_W, H = GAME_H, bs = GAME_BS;
		layer.innerHTML = '';
		var rects = garudButtonRects(W, H, bs);
		var btnEls = {};

		function pct(el, x, y, w, h) {
			el.style.left = (x / W * 100) + '%';
			el.style.top = (y / H * 100) + '%';
			el.style.width = (w / W * 100) + '%';
			el.style.height = (h / H * 100) + '%';
		}

		rects.forEach(function (r) {
			var el = document.createElement('div');
			el.className = 'touch-btn';
			el.dataset.touch = r.id;
			pct(el, r.x, r.y, r.w, r.h);
			el.style.backgroundImage = 'url("' + PACK + r.tex + '")';
			el.title = r.label;
			layer.appendChild(el);
			btnEls[r.id] = el;
		});

		// joystick fixe : 4bs × 4bs, coin bas-gauche (bs/2, H − 4.5bs)
		var joyOff = document.createElement('div');
		joyOff.className = 'joy-off';
		pct(joyOff, bs / 2, H - 4.5 * bs, 4 * bs, 4 * bs);
		joyOff.style.backgroundImage = 'url("' + PACK + 'lp_t_joystick_off.png")';
		joyOff.title = 'Joystick fixe';
		layer.appendChild(joyOff);

		var joyBg = document.createElement('div');
		joyBg.className = 'joy-bg';
		pct(joyBg, bs / 2, H - 4.5 * bs, 4 * bs, 4 * bs);
		joyBg.style.backgroundImage = 'url("' + PACK + 'lp_t_joystick_bg.png")';
		joyBg.style.display = 'none';
		layer.appendChild(joyBg);

		var joyKnob = document.createElement('div');
		joyKnob.className = 'joy-knob';
		// centre fixe (2.5bs, H − 2.5bs), knob 1.5bs
		pct(joyKnob, 2.5 * bs - 0.75 * bs, H - 2.5 * bs - 0.75 * bs, 1.5 * bs, 1.5 * bs);
		joyKnob.style.backgroundImage = 'url("' + PACK + 'lp_t_joystick_center.png")';
		joyKnob.style.display = 'none';
		layer.appendChild(joyKnob);

		// menu des contrôles supplémentaires (bouton hamburger, LuaCraft)
		var panel = document.createElement('div');
		panel.className = 'overflow-panel';
		var grid = document.createElement('div');
		grid.className = 'overflow-grid';
		OVERFLOW_ITEMS.forEach(function (item) {
			var it = document.createElement('div');
			it.className = 'overflow-item';
			var im = document.createElement('img');
			im.src = PACK + item.tex;
			im.alt = item.label;
			var tx = document.createElement('span');
			tx.textContent = item.label;
			it.appendChild(im);
			it.appendChild(tx);
			grid.appendChild(it);
		});
		panel.appendChild(grid);
		layer.appendChild(panel);

		return {
			rects: rects,
			btnEls: btnEls,
			joyOff: joyOff,
			joyBg: joyBg,
			joyKnob: joyKnob,
			setPressed: function (id, pressed) {
				if (btnEls[id]) btnEls[id].classList.toggle('pressed', !!pressed);
			},
			resetButtons: function () {
				Object.keys(btnEls).forEach(function (id) { btnEls[id].classList.remove('pressed', 'aux-on'); });
			},
			toggleOverflow: function (force) {
				var open = host.classList.contains('overflow-open');
				var next = force == null ? !open : !!force;
				host.classList.toggle('overflow-open', next);
				return next;
			},
			hideJoystick: function () {
				joyOff.style.display = 'block';
				joyBg.style.display = 'none';
				joyKnob.style.display = 'none';
			}
		};
	}

	function digitalDirections(dx, dy, threshold) {
		var dist = Math.sqrt(dx * dx + dy * dy);
		if (dist <= threshold || dist <= 0) return [];
		// Formule exacte de Garud (TouchScreenGUI::moveJoystick)
		var angle = Math.acos(clamp(dx / dist, -1, 1)) * 180 / Math.PI;
		if (dy < 0) angle *= -1;
		angle = ((angle + 180 + 22.5) % 360 + 360) % 360;
		if (angle < 45) return ['gauche'];
		if (angle < 90) return ['avant', 'gauche'];
		if (angle < 135) return ['avant'];
		if (angle < 180) return ['avant', 'droite'];
		if (angle < 225) return ['droite'];
		if (angle < 270) return ['arrière', 'droite'];
		if (angle < 315) return ['arrière'];
		return ['arrière', 'gauche'];
	}

	function setupGameInteraction(host, overlay) {
		var W = GAME_W, H = GAME_H, bs = GAME_BS;
		var threshold = 20; // touchscreen_threshold
		var fixedCenter = { x: 2.5 * bs, y: H - 2.5 * bs };
		var range = 1.5 * bs;
		var readout = $('#gameReadout');
		var defaultReadout = 'Touchez le monde : tap court = placer · maintien ≥ 500 ms = creuser';

		var ptr = {
			id: null, mode: null, button: null,
			startX: 0, startY: 0, startT: 0, moved: false, long: false,
			holdTimer: null, resetTimer: null
		};

		function setReadout(text) {
			if (!readout) return;
			readout.textContent = text;
		}

		function scheduleReset(ms) {
			clearTimeout(ptr.resetTimer);
			ptr.resetTimer = setTimeout(function () {
				if (!ptr.id) setReadout(defaultReadout);
			}, ms || 1700);
		}

		function logical(e) {
			var r = host.getBoundingClientRect();
			return {
				x: (e.clientX - r.left) / r.width * W,
				y: (e.clientY - r.top) / r.height * H
			};
		}

		function hitButton(p) {
			var rects = overlay.rects;
			for (var i = rects.length - 1; i >= 0; i--) {
				var r = rects[i];
				if (p.x >= r.x && p.x <= r.x + r.w && p.y >= r.y && p.y <= r.y + r.h) return r;
			}
			return null;
		}

		function updateJoystick(p) {
			var dx = p.x - fixedCenter.x;
			var dy = p.y - fixedCenter.y;
			var dist = Math.sqrt(dx * dx + dy * dy);
			var kx, ky;
			if (dist <= range) {
				// le knob suit le doigt dans le rayon de 1.5bs
				kx = p.x; ky = p.y;
			} else {
				// au-delà : knob bloqué sur le cercle de rayon 1.5bs
				kx = fixedCenter.x + dx / dist * range;
				ky = fixedCenter.y + dy / dist * range;
			}
			overlay.joyKnob.style.left = ((kx - 0.75 * bs) / W * 100) + '%';
			overlay.joyKnob.style.top = ((ky - 0.75 * bs) / H * 100) + '%';

			var dirs = digitalDirections(dx, dy, threshold);
			var aux = dist > range; // aux1 au-delà de 1.5bs
			overlay.setPressed('aux1', false);
			overlay.btnEls.aux1.classList.toggle('aux-on', aux);
			var txt = 'Joystick : ' + (dirs.length ? dirs.join(' + ') : 'centre');
			if (aux) txt += ' · aux1 (A) déclenché';
			setReadout(txt);
		}

		function activateJoystick(p, pointerId) {
			ptr.mode = 'joystick';
			overlay.joyOff.style.display = 'none';
			overlay.joyBg.style.display = 'block';
			overlay.joyKnob.style.display = 'block';
			if (host.setPointerCapture) { try { host.setPointerCapture(pointerId); } catch (err) { /* ignore */ } }
			updateJoystick(p);
		}

		function releasePointer() {
			clearTimeout(ptr.holdTimer);
			ptr.holdTimer = null;
			if (ptr.mode === 'joystick') {
				overlay.hideJoystick();
				overlay.btnEls.aux1.classList.remove('aux-on');
				setReadout('Joystick relâché');
				scheduleReset();
			} else if (ptr.mode === 'button') {
				if (ptr.button) overlay.setPressed(ptr.button, false);
				setReadout('Bouton « ' + ptr.buttonLabel + ' » relâché');
				scheduleReset();
			} else if (ptr.mode === 'world') {
				if (ptr.long) {
					setReadout('Maintien relâché : creusage terminé');
				} else if (!ptr.moved) {
					setReadout('Tap court : placer / utiliser (clic droit)');
				} else {
					setReadout('Glissement : caméra');
				}
				scheduleReset(2200);
			}
			ptr.id = null;
			ptr.mode = null;
			ptr.button = null;
			ptr.long = false;
		}

		host.addEventListener('pointerdown', function (e) {
			if (ptr.id != null) return;
			if (e.button != null && e.button !== 0 && e.pointerType === 'mouse') return;
			var p = logical(e);
			e.preventDefault();
			ptr.id = e.pointerId;
			ptr.startX = p.x; ptr.startY = p.y; ptr.startT = Date.now();
			ptr.moved = false; ptr.long = false;
			clearTimeout(ptr.resetTimer);

			// menu hamburger ouvert : un appui le referme
			if (host.classList.contains('overflow-open')) {
				overlay.toggleOverflow(false);
				setReadout(defaultReadout);
				ptr.id = null;
				return;
			}

			// zone joystick : cercle de 1.5bs autour du centre fixe, ou tiers gauche
			var ddx = p.x - fixedCenter.x;
			var ddy = p.y - fixedCenter.y;
			if (ddx * ddx + ddy * ddy <= range * range || p.x < W / 3) {
				activateJoystick(p, e.pointerId);
				return;
			}

			var hit = hitButton(p);
			if (hit) {
				if (hit.id === 'overflow') {
					overlay.toggleOverflow(true);
					setReadout('Contrôles supplémentaires ouverts');
					ptr.id = null;
					return;
				}
				ptr.mode = 'button';
				ptr.button = hit.id;
				ptr.buttonLabel = hit.label;
				overlay.setPressed(hit.id, true);
				setReadout('Bouton maintenu : ' + hit.label);
				return;
			}

			// monde : tap court = placer, maintien ≥ 500 ms = creuser
			ptr.mode = 'world';
			setReadout('Monde touché : relâchez pour placer, maintenez pour creuser');
			ptr.holdTimer = setTimeout(function () {
				if (ptr.mode === 'world' && !ptr.moved && !ptr.long) {
					ptr.long = true;
					setReadout('Maintien ≥ 500 ms : creuser (dig continu)');
				}
			}, 500);
		});

		host.addEventListener('pointermove', function (e) {
			if (ptr.id !== e.pointerId) return;
			var p = logical(e);
			if (ptr.mode === 'joystick') {
				updateJoystick(p);
				return;
			}
			if (ptr.mode === 'button') {
				// glisser hors d'un bouton le relâche ; glisser sur un autre le presse
				var hit = hitButton(p);
				var nextId = hit && hit.id !== 'overflow' ? hit.id : null;
				if (nextId !== ptr.button) {
					if (ptr.button) overlay.setPressed(ptr.button, false);
					ptr.button = nextId;
					if (nextId) {
						ptr.buttonLabel = hit.label;
						overlay.setPressed(nextId, true);
						setReadout('Bouton maintenu : ' + hit.label);
					} else {
						setReadout('Glissé hors du bouton : relâché');
					}
				}
				return;
			}
			if (ptr.mode === 'world') {
				var dx = p.x - ptr.startX, dy = p.y - ptr.startY;
				if (!ptr.moved && dx * dx + dy * dy > threshold * threshold) {
					ptr.moved = true;
					clearTimeout(ptr.holdTimer);
					setReadout('Glissement : caméra');
				}
			}
		});

		function endPointer(e) {
			if (ptr.id !== e.pointerId) return;
			releasePointer();
		}
		host.addEventListener('pointerup', endPointer);
		host.addEventListener('pointercancel', endPointer);
		host.addEventListener('lostpointercapture', function (e) {
			if (ptr.id === e.pointerId) releasePointer();
		});
	}

	// ---------------------------------------------------------------------
	// Modes d'aperçu et initialisation
	// ---------------------------------------------------------------------
	function setMode(mode) {
		state.mode = mode;
		$$('.mode-btn').forEach(function (b) { b.classList.toggle('active', b.dataset.mode === mode); });
		$$('.view').forEach(function (v) { v.classList.remove('active'); });
		var view = document.getElementById(mode + 'View');
		if (view) view.classList.add('active');
		if (window.lpNative) window.lpNative.onMode(mode);
	}

	function setTab(tab, subtab) {
		state.tab = tab;
		if (subtab) state.contentSubtab = subtab;
		if (window.lpNative) window.lpNative.setTab(tab, subtab);
	}

	var gameOverlay = null;
	var compareOverlay = null;

	function init() {
		var gameStage = $('#gameStage');
		var gameLayer = $('#gameTouchLayer');
		if (gameStage && gameLayer) {
			gameOverlay = buildGameOverlay(gameStage, gameLayer, true);
			setupGameInteraction(gameStage, gameOverlay);
		}
		var compareStage = $('#compareStage');
		var compareLayer = $('#compareTouchLayer');
		if (compareStage && compareLayer) {
			compareOverlay = buildGameOverlay(compareStage, compareLayer, false);
		}

		$$('.mode-btn').forEach(function (btn) {
			btn.addEventListener('click', function () { setMode(btn.dataset.mode); });
		});

		if (window.ResizeObserver) {
			var pending = null;
			var ro = new ResizeObserver(function () {
				if (state.mode !== 'menu') return;
				if (pending) cancelAnimationFrame(pending);
				pending = requestAnimationFrame(function () {
					if (window.lpNative) window.lpNative.render();
				});
			});
			ro.observe($('#menuStage'));
		}

		if (window.lpNative) window.lpNative.render();
		setMode('menu');

		// API pour les captures et tests
		window.lpPreview = {
			setMode: setMode,
			setTab: setTab,
			setBg: function (i) { if (window.lpNative) window.lpNative.setBg(i); },
			setSection: function (i) { if (window.lpNative) window.lpNative.setSection(i); },
			getState: function () { return { mode: state.mode, tab: state.tab, contentSubtab: state.contentSubtab }; },
			renderMenu: function () { if (window.lpNative) window.lpNative.render(); },
			gameOverlay: function () { return gameOverlay; }
		};
	}

	if (document.readyState === 'loading') {
		document.addEventListener('DOMContentLoaded', init);
	} else {
		init();
	}
})();
