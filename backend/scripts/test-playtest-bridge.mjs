import { createServer } from 'node:http';
import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import assert from 'node:assert/strict';
import { MongoMemoryServer } from 'mongodb-memory-server-core';
import mongoose from 'mongoose';
import { webkit } from 'playwright-core';
import bridge from './playtest-bridge.cjs';
import { startPlaytest } from './playtest.mjs';

// Use the exported game, a root URL and the same origin translation as the tunnel.
const mongo = await MongoMemoryServer.create({ binary: { version: '7.0.24' } });
process.env.MONGODB_URI = mongo.getUri();
process.env.MONGODB_DB = 'wwt_bridge_test';
let app, proxy, browser;
try {
	const key = randomBytes(18).toString('hex');
	app = await startPlaytest({port:0, key, demo:true});
	const host = 'test-43129.use.devtunnels.ms';
	const forward = bridge(new URL(app.url).host, host, key);
	let base;
	proxy = createServer((req,res) => {
		if (req.headers.origin === base) req.headers.origin = 'http://localhost:43129';
		req.headers.host = 'localhost:43129';
		forward(req,res);
	}).listen(0,'127.0.0.1');
	await once(proxy,'listening');
	base = 'http://127.0.0.1:' + proxy.address().port;
	const reset = base + '/api/development/reset';
	const post = (url, origin, data) => fetch(url,{method:'POST',headers:{origin,'content-type':'application/json'},body:JSON.stringify(data)});
	assert.equal((await post(reset,base,{})).status,403);
	assert.equal((await post(reset,'https://other.example',{})).status,403);
	assert.equal((await post(base+'/api/quadrants/acquire',base,{coordinates:[{x:0,y:0}]})).status,200);
	const before = await (await fetch(reset)).json();
	assert.equal(before.recipes,1);
	for(const [origin,site,status] of [['http://localhost:43129','cross-site',403],['http://localhost:43129','same-site',403],
		['https://other.example','same-origin',403],['https://'+host,'same-origin',409],['http://localhost:43129','same-origin',409]]) {
		const response = await fetch(reset,{method:'POST',headers:{origin,'sec-fetch-site':site,
			'x-wwt-world':'stale','content-type':'application/json'},body:'{}'});
		assert.equal(response.status,status);
	}
	browser = await webkit.launch();
	const page = await browser.newPage({viewport:{width:844,height:390},isMobile:true,hasTouch:true});
	page.setDefaultTimeout(45000);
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
	page.on('console', msg => console.log(msg.text().slice(0,150)));
	page.on('pageerror', error => console.error(error.message));
	page.on('response', response => console.log(response.status(), response.url().slice(base.length)));
	await page.goto(base);
	await screen('title');
	await page.waitForTimeout(400);
	await canvasTap(135,423);
	await screen('development');
	await canvasTap(200,270);
	await screen('reset');
	await canvasTap(200,270);
	await screen('development');
	assert.equal((await (await fetch(reset)).json()).worldId,before.worldId);
	await canvasTap(200,270);
	await screen('reset');
	await canvasTap(200,327);
	await screen('title');
	const after = await (await fetch(reset)).json();
	assert.equal(after.recipes,0);
	assert.notEqual(after.worldId,before.worldId);
	console.log('PASS: WebKit root playtest, origin checks, reset review, cancel and confirmation');
} finally {
	await browser?.close();
	for (const server of [proxy,app?.server]) {
		server?.close();
		server?.closeAllConnections();
	}
	await mongoose.disconnect();
	await mongo.stop();
}
