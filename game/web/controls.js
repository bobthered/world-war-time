// The side controls flank the centered 640 by 480 interface.
(() => {
	const canvas = document.querySelector('canvas');
	const stage = canvas.parentElement;
	const left = document.querySelector('#left');
	const right = document.querySelector('#right');
	const touch = navigator.maxTouchPoints > 0 || 'ontouchstart' in window ||
		matchMedia('(any-pointer:coarse)').matches || new URLSearchParams(location.search).has('touch');
	let send = () => {};
	let mode = 'title';
	const modes = {
		title: [[], ['up', 'confirm', 'down', 'back']],
		prologue: [[], []],
		echoes: [[], ['up','confirm','down','back']],
		pause: [[], ['up','confirm','down','back']],
		controls: [[], ['back']],
		development: [['left','right'], ['up','confirm','down','back']],
		cheats: [['left','right'], ['up','confirm','down','back']],
		loading: [[], ['retry', 'title']],
		fallen: [[], []],
		play: [['bag', 'map', 'journal', 'stick'], ['swap', 'heal', 'berry', 'guard', 'roll', 'attack']],
		offline: [['bag', 'map', 'retry', 'stick'], ['swap', 'heal', 'berry', 'guard', 'roll', 'attack']],
		enhance: [[], ['up','confirm','down','back']],
		travel: [['left','right'], ['up','confirm','down','back']],
		stats: [[], ['up','confirm','down','back']],
		armor: [['left','right'], ['up','confirm','down','back']],
		skills: [['left','right'], ['up','confirm','down','back']],
		recipes: [['left','right'], ['up','confirm','down','back']],
		bag: [['stats','skills','armor','recipes','sort','style','title'], ['up', 'left', 'right', 'down', 'confirm', 'drop', 'back']],
		bank: [['tab','sort'], ['up', 'left', 'right', 'down', 'confirm', 'back']],
		map: [['minus', 'plus'], ['center', 'travel', 'back']],
		smith: [[], ['one', 'two', 'three', 'four', 'back']],
		shop: [['journal','sell','repair'], ['one', 'two', 'three', 'four', 'back']],
		counter: [[], ['up', 'left', 'right', 'down', 'confirm', 'back']],
		journal: [['left'], ['right', 'confirm', 'retry', 'back']],
		talk: [[], ['up', 'confirm', 'down', 'back']],
		gate: [['one', 'two', 'three'], ['confirm', 'retry', 'back']]
	};
	const names = {
		attack: 'Strike', roll: 'Roll', guard: 'Guard', swap: 'Switch', heal: 'Heal',
		one: '1', two: '2', three: '3', four: '4', minus: '− Zoom', plus: '+ Zoom',
		left: '←', right: '→', up: '↑', down: '↓', tab: 'Switch grid', confirm: 'Select'
	};
	const icons = {
		attack:'M5 19 18 6l2-2-1 6-9 9M4 13l7 7M4 20l3-3',
		guard:'M12 3 4 6v6q1 6 8 9 7-3 8-9V6ZM12 4v16',
		roll:'M4 12a8 8 0 1 1 3 6M3 7l1 6 6-2',
		action:'M12 2l9 10-9 10L3 12ZM12 9v6M9 12h6',
		punch:'M5 13V7h3V4h3v3-4h3v4-2h3v6-3h3v7l-4 6H8l-5-7v-3l5 2',
		bag:'M4 8h16v13H4ZM8 8V4h8v4M4 14h16M12 12v4',
		map:'M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3ZM9 3v15M15 6v15',
		journal:'M5 3h14v18H5ZM9 3v18M12 8h4M12 12h4',
		heal:'M9 3h6v6h6v6h-6v6H9v-6H3V9h6Z',
		swap:'M4 8h16l-4-4M20 16H4l4 4'
	};
	const held = new Set(['attack','guard','roll']);
	function primaryButton(node) {
		const label = names.attack;
		node.dataset.kind = label === 'Punch' ? 'punch' : label === 'Strike' ? 'attack' : 'action';
		node.querySelector('path').setAttribute('d', icons[node.dataset.kind]);
		node.lastChild.textContent = label;
	}
	const pointers = new Map();
	// A private HTTP origin has no AudioWorklet. Decode the packed MP3s
	// with ordinary Web Audio nodes and resume only from user gestures.
	const clips = new Map();
	let context, music, playingKey;
	const FADE = 1.65;
	const fading = new Set();
	function ramp(node, target) {
		const gain = node.volumeNode?.gain;
		if (gain) {
			const now = context.currentTime;
			const from = gain.value;
			gain.cancelScheduledValues(now);
			gain.setValueAtTime(from,now);
			for (let i = 1; i <= 32; i++) {
				const t = i / 32;
				const volume = from * Math.cos(t*Math.PI/2) + target * Math.sin(t*Math.PI/2);
				gain.linearRampToValueAtTime(volume,now+t*FADE);
			}
			return;
		}
		const from = node.volume, start = performance.now();
		cancelAnimationFrame(node.fadeFrame);
		function step(now) {
			const t = Math.min(1,(now-start)/(1000*FADE));
			node.volume = from*Math.cos(t*Math.PI/2) + target*Math.sin(t*Math.PI/2);
			if (t < 1) node.fadeFrame = requestAnimationFrame(step);
			else if (!target) { node.pause(); fading.delete(node); }
		}
		node.fadeFrame = requestAnimationFrame(step);
	}
	function retire(node) {
		if (!node) return;
		fading.add(node);
		ramp(node,0);
		if (node.volumeNode) {
			node.onended = () => fading.delete(node);
			node.stop(context.currentTime+FADE+0.02);
		}
	}
	let track = 'vale', offset = 0;
	let sound = true;
	function effect(name, pitch = 1, loop = false) {
		const clip = clips.get(name);
		if (!sound || document.hidden || !clip) return;
		if (context && clip.buffer) {
			const node = context.createBufferSource();
			node.buffer = clip.buffer;
			node.playbackRate.value = pitch;
			node.loop = loop;
			const volume = context.createGain();
			node.volumeNode = volume;
			volume.gain.value = loop ? 0 : 1;
			if (loop) ramp(node,0.63);
			node.connect(volume).connect(context.destination);
			node.start(0, loop ? offset : 0);
			return node;
		}
		// Older browsers can still play a media element without Web Audio.
		const node = new Audio(clip.url);
		node.loop = loop;
		if (loop) node.currentTime = offset;
		node.volume = loop ? 0 : 1;
		node.playbackRate = pitch;
		node.play().catch(() => {
			if (music === node) {
				music = null;
				stage.dataset.audio = 'waiting';
			}
		});
		return node;
	}
	function startMusic() {
		const key = track + '/' + offset + '/' + stage.dataset.score;
		if (!sound || document.hidden || (music && playingKey === key) || !clips.has(track)) return;
		if (context && !clips.get(track).ready) return;
		// Keep the old source audible until the new MP3 is ready.
		const previous = music;
		music = effect(track, 1, true);
		playingKey = key;
		if (music instanceof HTMLAudioElement) {
			ramp(music,0.63);
			music.onplaying = () => { stage.dataset.audio = 'playing'; };
		} else if (music && context.state === 'running') stage.dataset.audio = 'playing';
		retire(previous);
	}
	function unlock() {
		if (!sound || document.hidden || !clips.size) return;
		const AudioAPI = window.AudioContext || window.webkitAudioContext;
		if (!context && AudioAPI) {
			try { context = new AudioAPI(); } catch { /* use media playback */ }
			if (context) {
				context.onstatechange = () => {
					if (sound && music) stage.dataset.audio = context.state === 'running' ? 'playing' : 'waiting';
				};
				for (const [name, clip] of clips) decode(name,clip);
			}
		}
		if (context && context.state !== 'running') context.resume().catch(() => {});
		startMusic();
	}
	function decode(name,clip) {
		const bytes = Uint8Array.from(atob(clip.data), c => c.charCodeAt(0));
		context.decodeAudioData(bytes.buffer, buffer => {
			clip.buffer = buffer;
			clip.ready = true;
			if (name === track) startMusic();
		}, () => { clip.ready = true; if (name === track) startMusic(); });
	}
	for (const event of ['pointerdown', 'touchend', 'click', 'keydown']) {
		document.addEventListener(event, unlock, {capture:true, passive:true});
	}
	function stopMusic() {
		if (music) fading.add(music);
		for (const node of fading) {
			if (node instanceof HTMLAudioElement) {
				cancelAnimationFrame(node.fadeFrame);
				node.pause();
			} else node.stop();
		}
		fading.clear();
		music = null;
		stage.dataset.audio = sound ? 'waiting' : 'off';
	}
	document.addEventListener('visibilitychange', () => {
		if (document.hidden) stopMusic();
		else if (context?.state === 'running') startMusic();
	});
	// Request the whole page in the click handler so the thumb controls stay visible.
	const full = document.querySelector('#full');
	const tip = document.querySelector('#screen-tip');
	const root = document.documentElement;
	const standalone = navigator.standalone || matchMedia('(display-mode: standalone)').matches;
	const expanded = () => document.fullscreenElement || document.webkitFullscreenElement;
	function updateFull() {
		const label = expanded() ? 'Exit full screen' : 'Full screen';
		full.querySelector('span').textContent = label;
		full.title = label;
		full.setAttribute('aria-label', label);
		full.hidden = !!standalone;
		resize();
	}
	function showTip() {
		tip.querySelector('p').textContent = /iPhone|iPad|iPod/.test(navigator.userAgent)
			? 'In Safari, tap Share → Add to Home Screen. Enable Open as Web App if shown, then launch the icon in landscape. Home Screen saves may be separate from Safari saves.'
			: 'This browser could not enter full screen. Try the browser’s full screen command or open the game in its own tab.';
		if (!tip.open) tip.showModal();
	}
	function toggleFull() {
		try {
			const result = expanded()
				? (document.exitFullscreen || document.webkitExitFullscreen).call(document)
				: (root.requestFullscreen || root.webkitRequestFullscreen).call(root);
			result?.catch(showTip);
			canvas.focus({preventScroll:true});
		} catch {
			showTip();
		}
	}
	if (!touch) {
		full.className = 'desktop';
		left.append(full);
	}
	full.addEventListener('click',toggleFull);
	for (const name of ['fullscreenchange','webkitfullscreenchange']) document.addEventListener(name,updateFull);
	for (const name of ['fullscreenerror','webkitfullscreenerror']) document.addEventListener(name,showTip);
	window.addEventListener('keydown',event => {
		if (event.key === 'Backspace' || event.key === 'F1') event.preventDefault();
		if (event.key !== 'F11' && !(event.altKey && event.key === 'Enter')) return;
		event.preventDefault();
		event.stopPropagation();
		if (!event.repeat && !tip.open) toggleFull();
	},true);
	let logicalWidth = 640, logicalHeight = 480;
	function fit() {
		// The canvas fills the screen. Keep the original 640 × 480 interface
		// centered between the thumb controls and render the world behind them.
		const width = stage.clientWidth, height = stage.clientHeight;
		if (!width || !height || (touch && width < height)) return;
		const inset = Math.max(parseFloat(getComputedStyle(left).left),parseFloat(getComputedStyle(right).right));
		const rail = touch ? Math.min(138,Math.max(96,(width - height*4/3)/2 - inset)) : 0;
		stage.style.setProperty('--rail',rail+'px');
		const scale = Math.min(height/480,Math.max(width/2,width-2*(rail+inset))/640);
		logicalWidth = Math.round(width/scale);
		logicalHeight = Math.round(height/scale);
		// The drawing buffer includes every display pixel, even on Retina screens.
		const w = Math.round(width * devicePixelRatio), h = Math.round(height * devicePixelRatio);
		if (canvas.width !== w) canvas.width = w;
		if (canvas.height !== h) canvas.height = h;
	}
	function resetPointers() {
		for (const [id, node] of pointers) {
			if (node.hasPointerCapture(id)) node.releasePointerCapture(id);
		}
		pointers.clear();
		document.querySelectorAll('.held').forEach(button => button.classList.remove('held'));
		const knob = document.querySelector('#knob');
		if (knob) knob.style.transform = '';
	}
	function cancel() {
		resetPointers();
		send('cancel');
	}
	function stick(node, event) {
		const rect = node.getBoundingClientRect();
		const x = (event.clientX - rect.left - rect.width / 2) / (rect.width * 0.43);
		const y = (event.clientY - rect.top - rect.height / 2) / (rect.height * 0.43);
		const distance = Math.max(1, Math.hypot(x,y));
		node.firstElementChild.style.transform = 'translate(' + x / distance * 67 + '%, ' + y / distance * 67 + '%)';
		send('stick',x / distance,y / distance);
	}
	function control(action) {
		const node = document.createElement('button');
		node.dataset.action = action;
		node.tabIndex = -1;
		if (action === 'stick') {
			node.id = 'stick';
			node.setAttribute('aria-label','Move');
			node.innerHTML = '<span id="knob"></span>';
		} else {
			const label = action === 'confirm' && mode === 'bag' ? 'Equip / use'
				: action === 'confirm' && ['skills','stats'].includes(mode) ? 'Spend'
				: action === 'confirm' && mode === 'armor' ? 'Craft'
				: action === 'confirm' && mode === 'enhance' ? 'Apply'
				: action === 'confirm' && mode === 'travel' ? 'Travel'
				: action === 'confirm' && mode === 'recipes' ? 'Make'
				: action === 'confirm' && mode === 'bank' ? 'Move'
				: action === 'confirm' && mode === 'gate' ? 'Enter'
				: action === 'confirm' && mode === 'counter' ? 'Confirm'
				: action === 'journal' && mode === 'shop' ? 'Story'
				: names[action] || action[0].toUpperCase() + action.slice(1);
			if (icons[action]) node.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + icons[action] + '"/></svg>';
			node.append(label);
			if (action === 'attack') primaryButton(node);
		}
		node.onpointerdown = event => {
			event.preventDefault();
			if ([...pointers.values()].includes(node)) return;
			pointers.set(event.pointerId,node);
			node.setPointerCapture(event.pointerId);
			node.classList.add('held');
			if (action === 'stick') stick(node,event);
			else send(action,true);
		};
		node.onpointermove = event => {
			if (action === 'stick' && pointers.get(event.pointerId) === node) stick(node,event);
		};
		node.onpointerup = node.onpointercancel = node.onlostpointercapture = event => {
			if (pointers.get(event.pointerId) !== node) return;
			pointers.delete(event.pointerId);
			node.classList.remove('held');
			if (held.has(action)) send(action,false);
			if (action === 'stick') {
				node.firstElementChild.style.transform = '';
				send('stick',0,0);
			}
		};
		return node;
	}
	window.playtest = {
		touch,
		get logicalWidth() { return logicalWidth; },
		get logicalHeight() { return logicalHeight; },
		prepareAudio(name, data) {
			const clip = { data, url: 'data:audio/mpeg;base64,' + data };
			clips.set(name, clip);
			if (context) decode(name,clip);
		},
		score(name, start, label) {
			const playing = !!music;
			track = name;
			offset = start;
			stage.dataset.score = label;
			if (playing || context) startMusic();
		},
		setSound(enabled) {
			sound = enabled;
			if (!enabled) stopMusic();
			else if (context) unlock();
		},
		effect,
		connectGame(callback) { send = callback; },
		setScreen(screen) { stage.dataset.screen = screen; },
		setPrimary(label) {
			names.attack = label;
			const attack = right.querySelector('[data-action="attack"]');
			if (attack) primaryButton(attack);
		},
		showControls(next) {
			// Godot already released actions. Never call back into a scene
			// being replaced or let a late pointerup clear a new press.
			resetPointers();
			mode = next;
			stage.dataset.mode = mode;
			left.replaceChildren(...modes[mode][0].map(control));
			right.replaceChildren(...modes[mode][1].map(control));
			if (mode === 'title' || mode === 'map') left.append(full);
			fit();
		}
	};
	if (touch) canvas.addEventListener('pointerdown', event => {
		if (!event.isPrimary || ['loading','fallen'].includes(mode)) return;
		event.preventDefault();
		const rect = canvas.getBoundingClientRect();
		send('tap', (event.clientX - rect.left) / rect.width,
			(event.clientY - rect.top) / rect.height);
	});
	window.addEventListener('blur',cancel);
	document.addEventListener('visibilitychange',cancel);
	window.addEventListener('pagehide',cancel);
	function resize() {
		cancel();
		requestAnimationFrame(fit);
	}
	window.addEventListener('resize',resize);
	window.addEventListener('pageshow',resize);
	window.visualViewport?.addEventListener('resize',resize);
	document.addEventListener('contextmenu',event => event.preventDefault());
	new ResizeObserver(fit).observe(stage);
	updateFull();
	fit();
})();
