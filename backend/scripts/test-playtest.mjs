import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { chromium, webkit } from 'playwright-core';
import { MongoMemoryServer } from 'mongodb-memory-server-core';
import mongoose from 'mongoose';
import { startPlaytest, exportGame } from './playtest.mjs';

if (!process.argv.includes('--reuse')) await exportGame();
const safari = process.argv.includes('--webkit');
const mongo = await MongoMemoryServer.create({ binary: { version: '7.0.24' }, instance: { ip: '127.0.0.1' } });
process.env.MONGODB_URI = mongo.getUri();
process.env.MONGODB_DB = 'wwt_phone_test';
let app, browser, page;
try {
	app = await startPlaytest({ port:0, demo:true, key:randomUUID() });
	const base = app.url;
	for (const path of ['../', 'world', '.env', 'api/quadrants', 'api/quadrants/acquire']) {
		assert.equal((await fetch(base + path)).status,404,path);
	}
	assert.equal((await fetch(base + 'api/quadrants/acquire', { method:'POST',headers:{origin:'https://other.example'} })).status,403);
	assert.equal((await fetch(base + 'api/world')).status,200);
	const resetPath = base + 'api/development/reset';
	assert.equal((await fetch(resetPath, { method:'POST' })).status,404);
	assert.equal((await fetch(resetPath, { method:'POST',headers:{origin:'https://other.example'} })).status,403);
	assert.equal((await fetch(new URL('/api/development/reset', base))).status,404);
	browser = safari ? await webkit.launch() : await chromium.launch({ channel: process.env.WWT_BROWSER || 'chrome', headless:true,
		args:['--enable-unsafe-swiftshader','--use-angle=swiftshader'] });
	page = await browser.newPage({ viewport:{width:844,height:390}, deviceScaleFactor:3, isMobile:true, hasTouch:true });
	page.setDefaultTimeout(40000);
	const errors = [];
	const requests = [];
	const worklets = [];
	// Observe actual Web Audio gain envelopes across the town-to-battle handoff.
	if (!safari) await page.addInitScript(() => {
		const original = AudioParam.prototype.linearRampToValueAtTime;
		const ramps = new Map();
		window.testRamps = ramps;
		AudioParam.prototype.linearRampToValueAtTime = function(value, time) {
			if (!ramps.has(this)) ramps.set(this, []);
			ramps.get(this).push({value, time});
			return original.call(this, value, time);
		};
	});
	// Reproduce the missing AudioWorklet API of an HTTP LAN page on loopback.
	// Keep AudioContext itself available so Godot would try to load the module.
	const noWorklet = !process.argv.includes('--normal-audio');
	if (noWorklet) {
		await page.addInitScript(() => {
			const audio = window.AudioContext || window.webkitAudioContext;
			for (let p = audio?.prototype; p; p = Object.getPrototypeOf(p)) {
				if (Object.hasOwn(p, 'audioWorklet')) delete p.audioWorklet;
			}
		});
	}
	// Worklet fetches can bypass Playwright's page request events.
	app.server.on('request', req => {
		if (req.url.endsWith('.worklet.js')) worklets.push(req.url);
	});
	page.on('pageerror',error => { errors.push(error.message); console.error(error.message); });
	page.on('console',msg => {
		if (msg.type() === 'error') errors.push(msg.text());
		if (msg.type() !== 'warning' || msg.text().includes('Godot')) console.log(msg.text().slice(0,250));
	});
	page.on('response',res => {
		if (res.url().includes('/api/')) {
			console.log(res.status(),res.url().slice(base.length));
			requests.push(res.url().slice(base.length));
		}
	});
	const shot = name => page.screenshot({ path:'../game/.godot/phone-' + name + '.png',scale:'css' });
	const mode = async name => {
		await page.waitForFunction(expected => document.querySelector('main').dataset.mode === expected ||
			document.querySelector('#loading span').textContent.includes('Could not start'), name);
		assert.equal(await page.locator('main').getAttribute('data-mode'),name,await page.locator('#loading span').textContent());
	};
	const tap = action => page.locator('[data-action="' + action + '"]').tap();
	const screen = name => page.locator('main[data-screen="' + name + '"]').waitFor();
	const canvas = page.locator('canvas');
	const canvasTap = async (x,y) => {
		const point = await canvas.evaluate((node,[x,y]) => {
			const box = node.getBoundingClientRect();
			const {logicalWidth:w, logicalHeight:h} = window.playtest;
			return [box.x+(x+Math.floor((w-640)/2))*box.width/w,
				box.y+(y+Math.floor((h-480)/2))*box.height/h];
		},[x,y]);
		await page.touchscreen.tap(...point);
	};
	await page.goto(base);
	assert.ok(await page.evaluate(() => window.playtest.touch));
	const supportsAudio = await page.evaluate(() => {
		const audio = window.AudioContext || window.webkitAudioContext;
		return window.isSecureContext && !!audio && 'audioWorklet' in audio.prototype;
	});
	if (noWorklet) assert.equal(supportsAudio,false);
	await mode('title');
	await page.waitForTimeout(2600);
	if (supportsAudio) assert.ok(worklets.length > 0, 'Expected normal Godot audio startup');
	else assert.equal(worklets.length,0, 'The fallback must skip audio worklets');
	console.log('Audio startup:',supportsAudio ? 'Godot driver available' : 'No worklet');
	await shot('title');
	// Seed just one sector in the throwaway DB, then exercise both reset paths
	// before the usual mobile tour. A successful reset leaves discovery blank.
	const seed = await fetch(base + 'api/quadrants/acquire', {
		method:'POST', headers:{origin:new URL(base).origin,'content-type':'application/json'},
		body:JSON.stringify({coordinates:[{x:0,y:0}]})
	});
	assert.equal(seed.status,200);
	const before = await seed.json();
	await canvasTap(135,423);
	await screen('development');
	await canvasTap(200,270);
	await screen('reset');
	await shot('reset');
	await canvasTap(200,270);
	await screen('development');
	assert.equal((await (await fetch(resetPath)).json()).worldId,before.worldId);
	await canvasTap(200,270);
	await screen('reset');
	await canvasTap(200,327);
	await screen('title');
	const after = await (await fetch(resetPath)).json();
	assert.equal(after.recipes,0);
	assert.notEqual(after.worldId,before.worldId);
	console.log('PASS: private touch reset, cancellation and empty world');

	await page.locator('#full').tap();
	await page.waitForFunction(() => document.fullscreenElement || document.webkitFullscreenElement || document.querySelector('#screen-tip').open);
	if (await page.locator('#screen-tip').isVisible()) {
		assert.ok(safari || !await page.evaluate(() => document.fullscreenEnabled));
		await page.locator('#screen-tip button').tap();
		console.log('PASS: fullscreen guidance and return');
	} else {
		assert.ok(await page.evaluate(() => (document.fullscreenElement || document.webkitFullscreenElement) === document.documentElement));
		await page.locator('#full').tap();
		await page.waitForFunction(() => !document.fullscreenElement && !document.webkitFullscreenElement);
		console.log('PASS: full page enters and exits with touch controls');
	}
	await canvasTap(135,303);
	if (!safari) {
		await page.locator('main[data-audio="playing"]').waitFor({timeout:6000});
		console.log('PASS: music started from the first tap');
	}
	await canvasTap(240,225);
	await page.locator('main[data-audio="off"]').waitFor({timeout:6000});
	await canvasTap(240,225);
	await tap('back');
	await canvasTap(135,343);
	await canvasTap(201,352);
	await mode('prologue');
	await canvasTap(80,445);
	await mode('title');
	await tap('back');
	assert.ok(!requests.includes('api/quadrants/acquire'), 'Intro preview must never discover land');
	await canvasTap(135,223);
	await screen('new');
	await canvasTap(240,176);
	await mode('prologue');
	await page.waitForTimeout(550);
	await shot('opening');
	await canvasTap(550,445);
	await page.waitForTimeout(500);
	await shot('hound');
	await canvasTap(405,445);
	for (let i = 0; i < 4; i++) await canvasTap(550,445);
	await mode('play');
	console.log('PASS: new game, illustrated prologue, previous card and entry to the Vale');
	await page.waitForTimeout(600);
	assert.equal(await page.locator('main').getAttribute('data-score'),'vale');
	await shot('game');
	assert.ok(await canvas.evaluate(node => {
		const box = node.getBoundingClientRect();
		return box.width === innerWidth && box.height === innerHeight &&
			node.width === Math.round(box.width * devicePixelRatio) &&
			node.height === Math.round(box.height * devicePixelRatio) &&
			window.playtest.logicalWidth > 640 && window.playtest.logicalHeight === 480;
	}), 'The overlay should use the full display resolution over a widescreen world');
	await canvasTap(578,93);
	await mode('pause');
	await canvasTap(303,204);
	await mode('controls');
	await page.waitForTimeout(400);
	await shot('controls');
	await canvasTap(510,75);
	await mode('pause');
	await canvasTap(305,163);
	await mode('play');
	console.log('PASS: edge-to-edge play, centered controls, Back and Resume');
	await page.setViewportSize({width:390,height:844});
	await page.locator('#rotate').waitFor();
	await page.setViewportSize({width:844,height:390});
	await page.locator('#rotate').waitFor({state:'hidden'});
	assert.equal(requests.filter(p => p === 'api/quadrants/acquire').length,1);
	assert.ok(requests.includes('api/assets/bank/1'));
	assert.equal(requests.filter(p => p === 'api/assets/enemies/1').length,1);
	assert.equal(requests.filter(p => p === 'api/assets/regions/1').length,1);
	for (const id of ['bestiary','fauna-meadow']) assert.equal(requests.filter(p => p === 'api/assets/'+id+'/1').length,1);
	assert.ok(!requests.some(p => /^api\/assets\/(wildlife|fauna-forest)/.test(p)));
	const session = safari ? null : await page.context().newCDPSession(page);
	const point = async (id,action) => {
		const box = await page.locator('[data-action="' + action + '"]').boundingBox();
		return { id, x:box.x+box.width/2, y:box.y+box.height/2 };
	};
	const pad = await page.locator('#stick').boundingBox();
	assert.ok(Math.abs(pad.width - pad.height) < 1 && pad.width >= 90);
	// Use the primary action at spawn. After the drag it can open the bank.
	await page.getByText('Gather',{exact:true}).waitFor();
	await tap('attack');
	if (session) {
		const stick = await point(1,'stick');
		const guard = await point(2,'guard');
		const touch = (type,...touchPoints) => session.send('Input.dispatchTouchEvent',{type,touchPoints});
		await touch('touchStart',stick);
		stick.x += 53;
		await touch('touchMove',stick);
		await page.waitForTimeout(450);
		await touch('touchStart',stick,guard);
		await page.waitForTimeout(350);
		await shot('guard');
		await touch('touchEnd');
	} else {
		await tap('guard');
	}
	await tap('roll');
	await tap('map');
	await mode('map');
	await page.waitForTimeout(350);
	await shot('map');
	await tap('travel');
	await mode('travel');
	await shot('travel');
	await tap('back');
	await mode('play');
	await tap('map');
	await mode('map');
	await tap('plus');
	await tap('back');
	await mode('play');
	await tap('journal');
	await mode('journal');
	await page.waitForTimeout(450);
	await shot('journal');
	await tap('confirm');
	await tap('back');
	await mode('play');
	await tap('bag');
	await mode('bag');
	await canvasTap(119,156);
	await tap('confirm');
	await page.waitForTimeout(350);
	await shot('bag');
	await tap('sort');
	await canvasTap(481,113);
	await mode('enhance');
	await tap('down');
	await tap('confirm');
	await shot('enhance');
	await tap('back');
	await mode('bag');
	for (const panel of ['stats','armor']) {
		await tap(panel);
		await mode(panel);
		await tap('down');
		await tap('confirm');
		await shot(panel);
		await tap('back');
		await mode('bag');
	}
	await tap('skills');
	await mode('skills');
	await canvasTap(249,190);
	await tap('confirm');
	await shot('skills');
	await tap('back');
	await mode('bag');
	await tap('recipes');
	await mode('recipes');
	await tap('down');
	await tap('confirm');
	await shot('recipes');
	await tap('back');
	await mode('bag');
	console.log('PASS: Waypoints, sorting, Enhance, Stats, Armor, Skills and Recipes touch selection and return to bag');
	await tap('title');
	await mode('title');
	await page.waitForTimeout(2100);
	await page.reload();
	await mode('title');
	await page.waitForTimeout(2450);
	await canvasTap(148,260);
	await page.waitForTimeout(350);
	await canvasTap(240,176);
	await mode('play');
	await shot('resume');
	// Start slot two at the known spawn. Slot one's position depends
	// on how many frames the device rendered during the guard test.
	await tap('bag');
	await mode('bag');
	await canvasTap(325,265);
	await mode('prologue');
	await canvasTap(78,446);
	await mode('play');
	// Sprint down the south road past the sanctuary to the first mantis. Leave a
	// pointer down through death and release it on the new scene.
	const move = await point(1,'stick');
	const toward = {id:1, x:move.x-55, y:move.y+50};
	let release;
	if (!safari) {
		const touch = (type,...touchPoints) => session.send('Input.dispatchTouchEvent',{type,touchPoints});
		await touch('touchStart',move);
		await touch('touchMove',toward);
		await page.locator('main[data-score="battle"]').waitFor();
		await touch('touchMove',move);
		release = () => touch('touchEnd');
	} else {
		// WebKit has single taps but no CDP multi-touch drag.
		await page.mouse.move(move.x,move.y);
		await page.mouse.down();
		await page.mouse.move(toward.x,toward.y);
		await page.locator('main[data-score="battle"]').waitFor();
		// Battle music starts outside melee reach. Walk into the encounter
		// before holding still for the death and respawn checks.
		await page.waitForTimeout(750);
		await page.mouse.move(move.x,move.y);
		release = () => page.mouse.up();
	}
	await page.locator('main[data-score="battle"]').waitFor();
	if (!safari) await page.locator('main[data-score="battle"][data-audio="playing"]').waitFor();
	if (!safari) {
		await page.waitForFunction(() => {
			const curves = [...window.testRamps.values()].map(points => points.slice(-32))
				.filter(points => points.length === 32 && points.at(-1).time - points[0].time > 1.5);
			return curves.some(out => out[0].value > 0.4 && out.at(-1).value < 0.01 &&
				curves.some(incoming => incoming[0].value < 0.1 && incoming.at(-1).value > 0.6 &&
					Math.abs(out[0].time - incoming[0].time) < 0.1));
		},null,{timeout:7000});
		console.log('PASS: simultaneous music fade in and fade out for over 1.5 seconds');
	}
	await mode('fallen');
	await page.waitForTimeout(850);
	await shot('death');
	await mode('play');
	await release();
	await page.getByText('Gather',{exact:true}).waitFor();
	assert.equal(await page.locator('[data-action="interact"]').count(),0);
	await tap('attack');
	await page.getByText('Punch',{exact:true}).waitFor();
	await page.waitForTimeout(550);
	await page.setViewportSize({width:780,height:360});
	await tap('bag');
	await mode('bag');
	await canvasTap(245,299);
	// Wait for Godot to draw the selection, then check the gold focus
	// inside the last cell. A successful Back tap alone cannot verify it.
	await page.waitForTimeout(600);
	const bagImage = await shot('respawn');
	const selected = await canvas.evaluate(async (node, png) => {
		const img = new Image();
		img.src = 'data:image/png;base64,' + png;
		await img.decode();
		const sample = document.createElement('canvas').getContext('2d');
		const box = node.getBoundingClientRect();
		const {logicalWidth:w, logicalHeight:h} = window.playtest;
		const sx = box.width/w, sy = box.height/h;
		sample.drawImage(img, box.x+(235+Math.floor((w-640)/2))*sx,
			box.y+(288+Math.floor((h-480)/2))*sy,25*sx,25*sy,0,0,25,25);
		const pixels = sample.getImageData(0,0,25,25).data;
		for (let i=0; i<pixels.length; i+=4) {
			if (pixels[i] > 210 && pixels[i+1] > 150 && pixels[i+2] < 140) return true;
		}
		return false;
	},bagImage.toString('base64'));
	assert.ok(selected,'The bottom-right cell should have the gold highlight after respawn');
	await canvasTap(515,52);
	await mode('play');
	// Go northwest to the shop, then approach the counter inside.
	async function walkTo(label,dx,dy) {
		const walk = await point(1,'stick');
		await page.mouse.move(walk.x,walk.y);
		await page.mouse.down();
		await page.mouse.move(walk.x+dx,walk.y+dy);
		await page.getByText(label,{exact:true}).waitFor({timeout:15000});
		await page.mouse.up();
	}
	await walkTo('Enter',-3,-44);
	await tap('attack');
	await page.getByText('Leave',{exact:true}).waitFor();
	await walkTo('Talk',13,-38);
	await tap('attack');
	await mode('talk');
	await page.waitForTimeout(500);
	await shot('talk');
	await canvasTap(270,317);
	await page.waitForTimeout(400);
	await shot('story');
	await canvasTap(260,272);
	await canvasTap(260,272);
	await mode('shop');
	console.log('PASS: contextual Talk, touch replies and merchant access');
	await page.waitForTimeout(400);
	await shot('shop');
	await canvasTap(131,396);
	await mode('counter');
	await canvasTap(216,87);
	await canvasTap(113,168);
	await page.waitForTimeout(450);
	await shot('materials');
	await tap('back');
	await mode('shop');
	console.log('PASS: open the materials catalog and select the second page');
	await canvasTap(296,399);
	await mode('counter');
	await canvasTap(244,368);
	await tap('right');
	await page.waitForTimeout(400);
	await shot('plans');
	await tap('back');
	await mode('shop');
	await tap('sell');
	await mode('counter');
	await canvasTap(76,150);
	await tap('back');
	await mode('shop');
	await tap('repair');
	await mode('counter');
	await tap('confirm');
	await page.waitForTimeout(400);
	await shot('repair');
	await tap('back');
	await mode('shop');
	console.log('PASS: sell, repair, grid selection and return to shop');
	await tap('back');
	await mode('play');
	await walkTo('Leave',-13,38);
	await tap('attack');
	await page.getByText('Enter',{exact:true}).waitFor();
	await tap('map');
	await mode('map');
	await tap('back');
	await mode('play');
	await tap('bag');
	await mode('bag');
	await tap('title');
	await mode('title');
	console.log('PASS: held pointer through death, unarmed respawn, resized bag, map and title');
	// Remove slot two in the disposable browser profile, then prove it is
	// still empty after a reload. A failed deletion would stop on Overwrite.
	// Web saves sync asynchronously. Observe the persisted snapshot names
	// before reloading, including on slow software-rendered test browsers.
	const slotTwoStored = () => page.evaluate(() => new Promise((resolve,reject) => {
		const open = indexedDB.open('/userfs');
		open.onerror = () => reject(open.error);
		open.onsuccess = () => {
			const db = open.result;
			const keys = db.transaction('FILE_DATA').objectStore('FILE_DATA').getAllKeys();
			keys.onsuccess = () => resolve(keys.result.some(path => /\/journeys\/slot-2-[01]\.json$/.test(path)));
			keys.onerror = () => reject(keys.error);
			db.close();
		};
	}));
	async function waitForSlotTwo(expected) {
		const deadline = Date.now() + 20000;
		while (await slotTwoStored() !== expected) {
			assert.ok(Date.now() < deadline, 'Timed out waiting for browser storage to ' + (expected ? 'save' : 'delete') + ' slot two');
			await page.waitForTimeout(250);
		}
	}
	await screen('title');
	await waitForSlotTwo(true);
	await canvasTap(128,380);
	await screen('delete');
	await canvasTap(240,225);
	await screen('erase');
	await shot('delete');
	await canvasTap(261,297);
	await screen('delete');
	await canvasTap(240,225);
	await screen('erase');
	await canvasTap(252,351);
	await screen('delete');
	await waitForSlotTwo(false);
	await page.reload();
	await mode('title');
	await screen('title');
	await canvasTap(128,223);
	await screen('new');
	await canvasTap(240,225);
	await mode('prologue');
	await canvasTap(80,445);
	await mode('play');
	await tap('bag');
	await mode('bag');
	await tap('title');
	await mode('title');
	await page.waitForTimeout(2400);
	await canvasTap(128,223);
	await screen('new');
	await canvasTap(240,176);
	await screen('overwrite');
	await shot('replace');
	await canvasTap(252,351);
	await mode('prologue');
	await canvasTap(80,445);
	await mode('play');
	console.log('PASS: cancel deletion, delete, reload, reuse a slot and confirm overwrite by touch');
	assert.equal(requests.filter(p => p === 'api/quadrants/acquire').length,1);
	await canvasTap(578,93);
	await mode('pause');
	await canvasTap(306,378);
	await mode('cheats');
	await canvasTap(180,124); // no damage
	await canvasTap(455,124); // infinite stamina
	await canvasTap(432,174); // 2x movement
	await canvasTap(372,221); // 100 levels
	await canvasTap(311,269); // 10 stat points
	await canvasTap(432,318); // 1000 skill points
	await page.waitForTimeout(500);
	await shot('cheats');
	await canvasTap(124,366);
	await mode('stats');
	await tap('confirm');
	await tap('back');
	await mode('cheats');
	await canvasTap(320,366);
	await mode('skills');
	await tap('confirm');
	await tap('back');
	await mode('cheats');
	await canvasTap(490,366); // master skills
	await canvasTap(456,425);
	await mode('play');
	await canvasTap(578,93);
	await mode('pause');
	await canvasTap(306,378);
	await mode('cheats');
	await canvasTap(140,425);
	await canvasTap(140,425);
	await mode('play');
	console.log('PASS: temporary cheats, both training pages and restore by touch');
	assert.deepEqual(errors,[]);
	console.log('PASS: mobile WebGL, private routes, touch navigation, combat controls, map, journal, bag and reload.');
} catch (error) {
	if (page) await page.screenshot({path:'../game/.godot/phone-error.png',scale:'css',timeout:3500}).catch(()=>{});
	throw error;
} finally {
	app?.server.close();
	app?.server.closeAllConnections();
	await mongoose.disconnect();
	await mongo.stop();
	await page?.context().close();
	await browser?.close();
}
