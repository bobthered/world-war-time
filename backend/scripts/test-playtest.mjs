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
		const box = await canvas.boundingBox();
		await page.touchscreen.tap(box.x+box.width*x/640,box.y+box.height*y/480);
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
	await page.waitForTimeout(350);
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
	await page.setViewportSize({width:390,height:844});
	await page.locator('#rotate').waitFor();
	await page.setViewportSize({width:844,height:390});
	await page.locator('#rotate').waitFor({state:'hidden'});
	assert.equal(requests.filter(p => p === 'api/quadrants/acquire').length,1);
	assert.ok(requests.includes('api/assets/bank/1'));
	assert.equal(requests.filter(p => p === 'api/assets/enemies/1').length,1);
	assert.equal(requests.filter(p => p === 'api/assets/regions/1').length,1);
	assert.ok(!requests.some(p => /^api\/assets\/(wildlife|bestiary|fauna-)/.test(p)));
	const session = safari ? null : await page.context().newCDPSession(page);
	const point = async (id,action) => {
		const box = await page.locator('[data-action="' + action + '"]').boundingBox();
		return { id, x:box.x+box.width/2, y:box.y+box.height/2 };
	};
	const pad = await page.locator('#stick').boundingBox();
	assert.ok(Math.abs(pad.width - pad.height) < 1 && pad.width >= 90);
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
	await tap('attack');
	await tap('roll');
	await tap('map');
	await mode('map');
	await page.waitForTimeout(350);
	await shot('map');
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
	await tap('skills');
	await mode('skills');
	await canvasTap(235,193);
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
	console.log('PASS: Skills and Recipes touch selection and return to bag');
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
	// Run southeast toward the stream beetle at (+10, -4). Leave a
	// pointer down through death and release it on the new scene.
	const move = await point(1,'stick');
	const toward = {id:1, x:move.x+25, y:move.y+59};
	let release;
	if (!safari) {
		const touch = (type,...touchPoints) => session.send('Input.dispatchTouchEvent',{type,touchPoints});
		await touch('touchStart',move);
		await touch('touchMove',toward);
		await page.waitForTimeout(1800);
		await touch('touchMove',move);
		release = () => touch('touchEnd');
	} else {
		// WebKit has single taps but no CDP multi-touch drag.
		await page.mouse.move(move.x,move.y);
		await page.mouse.down();
		await page.mouse.move(toward.x,toward.y);
		await page.waitForTimeout(1800);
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
		sample.drawImage(img, box.x + 235 * box.width / 640, box.y + 288 * box.height / 480,
			25 * box.width / 640, 25 * box.height / 480, 0, 0, 25, 25);
		const pixels = sample.getImageData(0,0,25,25).data;
		for (let i=0; i<pixels.length; i+=4) {
			if (pixels[i] > 210 && pixels[i+1] > 150 && pixels[i+2] < 140) return true;
		}
		return false;
	},bagImage.toString('base64'));
	assert.ok(selected,'The bottom-right cell should have the gold highlight after respawn');
	await canvasTap(515,52);
	await mode('play');
	// The isometric camera projects the walk from spawn towards Mira almost straight up.
	const walk = await point(1,'stick');
	await page.mouse.move(walk.x,walk.y);
	await page.mouse.down();
	await page.mouse.move(walk.x,walk.y-53);
	await page.getByText('Talk',{exact:true}).waitFor({timeout:12000});
	await page.mouse.up();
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
	await screen('title');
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
	await page.waitForTimeout(2400);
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
	await canvasTap(240,176);
	await page.waitForTimeout(330);
	await shot('replace');
	await canvasTap(252,351);
	await mode('prologue');
	await canvasTap(80,445);
	await mode('play');
	console.log('PASS: cancel deletion, delete, reload, reuse a slot and confirm overwrite by touch');
	assert.equal(requests.filter(p => p === 'api/quadrants/acquire').length,1);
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
