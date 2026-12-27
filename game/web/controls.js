// The side controls sit outside Godot's 640 by 480 drawing surface.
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
		loading: [[], ['retry', 'title']],
		fallen: [[], []],
		play: [['bag', 'map', 'journal', 'stick'], ['swap', 'heal', 'interact', 'guard', 'roll', 'attack']],
		offline: [['bag', 'map', 'retry', 'stick'], ['swap', 'heal', 'interact', 'guard', 'roll', 'attack']],
		bag: [['craft', 'style', 'swap', 'heal', 'title'], ['up', 'left', 'right', 'down', 'confirm', 'drop', 'back']],
		bank: [['tab'], ['up', 'left', 'right', 'down', 'confirm', 'back']],
		map: [['minus', 'plus'], ['center', 'back']],
		shop: [['journal'], ['one', 'two', 'three', 'four', 'back']],
		journal: [['left'], ['right', 'retry', 'back']],
		talk: [[], ['retry', 'back']],
		gate: [['one', 'two', 'three'], ['confirm', 'retry', 'back']]
	};
	const names = {
		attack: 'Strike', interact: 'Use', roll: 'Roll', guard: 'Guard', swap: 'Switch', heal: 'Heal',
		one: '1', two: '2', three: '3', four: '4', minus: '− Zoom', plus: '+ Zoom',
		left: '←', right: '→', up: '↑', down: '↓', tab: 'Switch grid', confirm: 'Select'
	};
	const icons = {
		attack:'M5 19 18 6l2-2-1 6-9 9M4 13l7 7M4 20l3-3',
		guard:'M12 3 4 6v6q1 6 8 9 7-3 8-9V6ZM12 4v16',
		roll:'M4 12a8 8 0 1 1 3 6M3 7l1 6 6-2',
		interact:'M12 2l9 10-9 10L3 12ZM12 9v6M9 12h6',
		bag:'M4 8h16v13H4ZM8 8V4h8v4M4 14h16M12 12v4',
		map:'M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3ZM9 3v15M15 6v15',
		journal:'M5 3h14v18H5ZM9 3v18M12 8h4M12 12h4',
		heal:'M9 3h6v6h6v6h-6v6H9v-6H3V9h6Z',
		swap:'M4 8h16l-4-4M20 16H4l4 4'
	};
	const held = new Set(['attack','guard','roll','interact']);
	const pointers = new Map();
	function fit() {
		// Size in whole physical pixels. Keep room for two thumbs, including Safari's safe areas.
		const ratio = window.devicePixelRatio || 1;
		const width = stage.clientWidth;
		const margin = touch ? Math.min(116, width * 0.16) : 0;
		const scale = Math.min((width - margin * 2) / 640, stage.clientHeight / 480);
		const pixels = Math.floor(scale * ratio);
		const zoom = pixels >= 1 ? pixels / ratio : scale;
		canvas.style.width = (640 * zoom) + 'px';
		canvas.style.height = (480 * zoom) + 'px';
	}
	function cancel() {
		pointers.clear();
		document.querySelectorAll('.held').forEach(button => button.classList.remove('held'));
		const knob = document.querySelector('#knob');
		if (knob) knob.style.transform = '';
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
				: action === 'confirm' && mode === 'bank' ? 'Move'
				: action === 'confirm' && mode === 'gate' ? 'Enter'
				: action === 'journal' && mode === 'shop' ? 'Story'
				: names[action] || action[0].toUpperCase() + action.slice(1);
			if (icons[action]) node.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + icons[action] + '"/></svg>';
			node.append(label);
		}
		node.onpointerdown = event => {
			event.preventDefault();
			if ([...pointers.values()].includes(action)) return;
			pointers.set(event.pointerId,action);
			node.setPointerCapture(event.pointerId);
			node.classList.add('held');
			if (action === 'stick') stick(node,event);
			else send(action,true);
		};
		node.onpointermove = event => {
			if (action === 'stick' && pointers.get(event.pointerId) === action) stick(node,event);
		};
		node.onpointerup = node.onpointercancel = node.onlostpointercapture = event => {
			if (!pointers.delete(event.pointerId)) return;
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
		connectGame(callback) { send = callback; },
		showControls(next) {
			cancel();
			mode = next;
			stage.dataset.mode = mode;
			left.replaceChildren(...modes[mode][0].map(control));
			right.replaceChildren(...modes[mode][1].map(control));
		}
	};
	window.addEventListener('blur',cancel);
	document.addEventListener('visibilitychange',cancel);
	window.addEventListener('pagehide',cancel);
	window.addEventListener('resize',() => { cancel(); fit(); });
	document.addEventListener('contextmenu',event => event.preventDefault());
	new ResizeObserver(fit).observe(stage);
	fit();
})();
