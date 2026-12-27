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
	app = await startPlaytest({ port:43130, demo:true, key:randomUUID() });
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
	// Reproduce the missing AudioWorklet API of an HTTP LAN page on loopback.
	// Keep AudioContext itself available so Godot would try to load the module.
	const silent = !process.argv.includes('--normal-audio');
	if (silent) {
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
	if (silent) assert.equal(supportsAudio,false);
	await mode('title');
	await page.waitForTimeout(2600);
	if (supportsAudio) assert.ok(worklets.length > 0, 'Expected normal Godot audio startup');
	else assert.equal(worklets.length,0, 'The fallback must skip audio worklets');
	console.log('Audio startup:',supportsAudio ? 'Web Audio' : 'silent fallback');
	await shot('title');
	await canvasTap(135,223);
	await page.waitForTimeout(350);
	await canvasTap(240,176);
	await mode('play');
	await page.waitForTimeout(600);
	await shot('game');
	await page.setViewportSize({width:390,height:844});
	await page.locator('#rotate').waitFor();
	await page.setViewportSize({width:844,height:390});
	await page.locator('#rotate').waitFor({state:'hidden'});
	assert.equal(requests.filter(p => p === 'api/quadrants/acquire').length,1);
	assert.ok(requests.includes('api/assets/bank/1'));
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
	await tap('plus');
	await tap('back');
	await mode('play');
	await tap('journal');
	await mode('journal');
	await tap('back');
	await mode('play');
	await tap('bag');
	await mode('bag');
	await canvasTap(119,156);
	await tap('confirm');
	await page.waitForTimeout(350);
	await shot('bag');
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
