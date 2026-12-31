import { Ajv2020 } from 'ajv/dist/2020.js';
import { readFileSync } from 'node:fs';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { randomUUID, createHash } from 'node:crypto';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';

// Exercise the actual production server, with no writes to the user's world database.
const database = `wwt_test_${randomUUID().replaceAll('-', '').slice(0, 24)}`;
const browser = process.argv.includes('--browser');
const base = browser ? 'http://127.0.0.1:43128' : 'http://127.0.0.1:43127';
const validate = new Ajv2020().compile(JSON.parse(readFileSync('docs/acquire-response.schema.json', 'utf8')));
let child;
let connection;
let phase = 'connecting to the isolated database';
async function start(offline = false, demo = false) {
	phase = 'starting the HTTP server';
	child = spawn(process.execPath, [browser ? 'build-browser' : 'build'], {
		env: { ...process.env, WWT_DEMO: demo ? '1' : '0', MONGODB_DB: database, HOST: '127.0.0.1', PORT: new URL(base).port, ...(offline ? { MONGODB_URI: '' } : {}) }, stdio: 'pipe'
	});
	let logs = '';
	child.stdout.on('data', (chunk) => { logs += chunk; });
	child.stderr.on('data', () => {});
	for (let i = 0; i < 100; i++) {
		if (child.exitCode !== null) throw new Error('HTTP test server exited before startup.');
		if (logs.includes('Listening on ' + base)) return;
		await new Promise((resolve) => setTimeout(resolve, 100));
	}
	throw new Error('HTTP test server startup timed out.');
}
async function stop() {
	if (child && child.exitCode === null) { const exited = once(child, 'exit'); child.kill(); await exited; }
}
const request = (path, init) => {
	phase = `${init?.method || 'GET'} ${path}`;
	return fetch(`${base}${path}`, { ...init, signal: AbortSignal.timeout(30000) });
};
const post = (body, headers = {}) => request('/api/quadrants/acquire', {
	method: 'POST', headers: { 'content-type': 'application/json', ...headers }, body: typeof body === 'string' ? body : JSON.stringify(body)
});

try {
	if (!process.env.MONGODB_URI) throw new Error('MONGODB_URI is required.');
	connection = await mongoose.createConnection(process.env.MONGODB_URI, { dbName: database, serverSelectionTimeoutMS: 10000 }).asPromise();
	await start(true);
	assert.equal((await request('/api/world')).status, 503);
	assert.match(await (await request('/world')).text(), /World storage unavailable/);
	assert.equal((await request('/api/assets')).status, 200);
	await stop();
	await start();
	assert.equal((await request('/')).status, 200);
	assert.equal((await (await request('/api/world')).json()).worldId, null);
	assert.equal((await (await request('/api/world/stats')).json()).recipes, 0);
	assert.equal((await (await request('/api/world/diagnostics')).json()).status, 'insufficient');
	assert.equal((await request('/api/world/diagnostics?radius=5')).status, 400);
	assert.equal(await connection.collection('world_identity').countDocuments(), 0);
	assert.equal((await request('/api/bosses/1')).status, 404);
	assert.equal((await request('/world')).status, 200);
	assert.equal((await request('/api/quadrants/0/0')).status, 404);
	assert.equal((await connection.collection('quadrant_recipes').countDocuments()), 0);
	assert.equal((await connection.collection('boundary_sites').countDocuments()), 0);
	for (const body of ['{', ' '.repeat(4097), { coordinates: [] }, { coordinates: Array(10).fill({ x: 0, y: 0 }) }]) {
		assert.equal((await post(body)).status, 400);
	}
	assert.equal((await post({ coordinates: [{ x: 0, y: 0 }] }, { origin: 'https://not-this-server.example' })).status, 403);
	if (browser) {
		phase = 'browser';
		const { exerciseAtlas } = await import('./atlas-browser.mjs');
		await exerciseAtlas(base);
	}
	const coordinates = Array.from({ length: 9 }, (_, i) => ({ x: i % 3 - 1, y: Math.floor(i / 3) - 1 }));
	const response = await post({ coordinates });
	assert.equal(response.status, 200);
	const initial = await response.json();
	assert.ok(validate(initial), JSON.stringify(validate.errors));
	assert.equal((await (await request('/api/world')).json()).worldId, initial.worldId);
	const firstBoss = await (await request('/api/bosses/1')).json();
	assert.equal(firstBoss.worldId, initial.worldId);
	assert.deepEqual(firstBoss.entrance, { x: 0, y: 0, feature: 'gate' });
	const secondBoss = await (await request('/api/bosses/2')).json();
	assert.deepEqual(secondBoss.entrance, { x: 3, y: 0, east: 250, north: 0, feature: 'gate' });
	assert.deepEqual(secondBoss.trials.map((t) => t.kind), ['search', 'supply', 'hunt']);
	assert.equal((await request('/api/bosses/0')).status, 400);
	assert.equal((await (await request('/api/bosses/10001')).json()).tier, 10001);
	assert.deepEqual(initial.recipes.map((r) => r.coordinate), coordinates);
	const east = [{ x: 2, y: -1 }, { x: 2, y: 0 }, { x: 2, y: 1 }];
	assert.equal((await post({ coordinates: east }, { 'X-WWT-Level': '1000001' })).status, 400);
	const eastResponse = await post({ coordinates: east }, { 'X-WWT-Level': '100000' });
	assert.equal(eastResponse.status, 200);
	const strip = await eastResponse.json();
	assert.deepEqual(strip.recipes.map((r) => r.coordinate), east);
	// The browser tour already discovered this strip without a level header.
	assert.deepEqual(strip.recipes.map((r) => r.difficulty.level), Array(3).fill(browser ? 2 : 110000));
	assert.deepEqual(await (await post({ coordinates: east }, { 'X-WWT-Level': '77' })).json(), strip);
	assert.equal(await connection.collection('quadrant_recipes').countDocuments(), 12);
	const stats = await (await request('/api/world/stats')).json();
	assert.deepEqual([stats.recipes, stats.sites, stats.areaKm2, stats.placements], [12, 168, 7.68, 12]);
	assert.deepEqual([stats.minX, stats.maxX, stats.minY, stats.maxY], [-1, 2, -1, 1]);
	const report = await (await request('/api/world/diagnostics')).json();
	assert.deepEqual([report.status, report.edges, report.corners, report.samples], ['passed', 17, 12, 301]);
	const map = await request('/world');
	assert.equal(map.status, 200);
	assert.ok((await map.text()).includes('Inspect quadrant 0, 0'));
	assert.equal((await request('/world/0/0')).status, 200);
	assert.equal((await request('/api/quadrants?radius=5')).status, 400);
	const inspect = await (await request('/api/quadrants?x=0&y=0&radius=2')).json();
	assert.equal(inspect.quadrants.length, 12);
	assert.ok(initial.recipes.every((r) => r.contentVersion === 'frontier-v6' && Number.isFinite(r.terrain.biome) && Number.isInteger(r.terrain.hueShift)
		&& !r.terrain.regions && !r.terrain.mix && r.assets.filter(a => a.id.startsWith('fauna-')).length === (Number.isInteger(r.terrain.biome) ? 1 : 2)));
	for (const id of ['prototype-landmark','biomes','bank','wildlife','regions','bestiary','fauna-meadow']) assert.ok(initial.assets.some(a => a.id === id));
	for (const asset of initial.assets) {
		const stored = await connection.collection('asset_revisions').findOne({ _id: asset.id + '/' + asset.revision });
		assert.equal(stored.sha256, asset.sha256);
		assert.equal(createHash('sha256').update(stored.payload.buffer).digest('hex'), asset.sha256);
		const download = await request(asset.url);
		assert.equal(download.status, 200);
		const bytes = Buffer.from(await download.arrayBuffer());
		assert.equal(bytes.length, asset.bytes);
		assert.equal(createHash('sha256').update(bytes).digest('hex'), asset.sha256);
	}
	assert.equal((await request('/api/assets/prototype-landmark/999')).status, 404);
	assert.equal(await connection.collection('quadrant_recipes').countDocuments(), 12);
	assert.deepEqual(await (await request('/api/world/stats')).json(), stats);
	assert.equal(await connection.collection('world_identity').countDocuments(), 1);
	await stop();
	await start();
	assert.deepEqual(await (await post({ coordinates })).json(), initial);
	assert.deepEqual(await (await request('/api/bosses/1')).json(), firstBoss);
	assert.equal(await connection.collection('asset_revisions').countDocuments({ _id: 'bank/1' }), 1);
	const bank = await connection.collection('asset_revisions').findOne({ _id: 'bank/1' });
	await connection.collection('asset_revisions').updateOne({ _id: 'bank/1' }, { $set: { payload: Buffer.from('broken') } });
	assert.equal((await request('/api/assets/bank/1')).status, 409);
	// Break a shared site only inside this run's scratch database.
	assert.equal(connection.name, database);
	assert.equal((await connection.collection('boundary_sites').deleteOne({ _id: '4,0' })).deletedCount, 1);
	assert.equal((await (await request('/api/world/diagnostics')).json()).status, 'failed');
	assert.equal((await post({ coordinates: [{ x: 3, y: 0 }] })).status, 409);
	assert.equal(await connection.collection('boundary_sites').countDocuments(), 167);
	assert.equal(await connection.collection('quadrant_recipes').countDocuments(), 12);
	// Test the desktop development path with only the disposable database.
	const path = '/api/development/reset';
	const reset = (id, more = {}) => request(path, { method: 'POST', headers: { 'content-type': 'application/json', ...(id ? { 'X-WWT-World': id } : {}), ...more } });
	assert.equal((await request(path)).status, 404);
	assert.equal((await reset(initial.worldId)).status, 404);
	await connection.collection('asset_revisions').replaceOne({ _id: 'bank/1' }, bank);
	await stop();
	await start(false, true);
	assert.deepEqual(await (await request(path)).json(), { schemaVersion: 1, worldId: initial.worldId, recipes: 12 });
	assert.ok([403, 404].includes((await reset(initial.worldId, { origin: base })).status));
	assert.equal((await reset(initial.worldId, { 'x-forwarded-for': '192.0.2.1' })).status, 404);
	assert.equal((await reset()).status, 400);
	assert.equal((await reset(randomUUID())).status, 409);
	let id = initial.worldId;
	for (let i = 0; i < 2; i++) {
		const results = await Promise.all([reset(id), reset(id)]);
		assert.deepEqual(results.map(r => r.status).sort(), [200, 409]);
		const next = await results.find(r => r.ok).json();
		assert.notEqual(next.worldId, id);
		assert.equal((await post({ coordinates }, { 'X-WWT-World': id })).status, 409);
		const empty = await (await request('/api/world/stats')).json();
		assert.deepEqual([empty.recipes, empty.sites], [0, 0]);
		assert.equal((await request('/api/quadrants/0/0')).status, 404);
		id = next.worldId;
		const fresh = await (await post({ coordinates }, { 'X-WWT-World': id })).json();
		assert.ok(validate(fresh));
		assert.equal(fresh.worldId, id);
		assert.equal(fresh.recipes.length, 9);
		assert.equal((await (await request('/api/world/stats')).json()).recipes, 9);
		assert.equal((await (await request('/api/world/diagnostics')).json()).status, 'passed');
	}
	await stop();
	await start();
	assert.equal((await (await request('/api/world')).json()).worldId, id);
	assert.equal((await (await request('/api/world/stats')).json()).recipes, 9);
	assert.equal((await connection.collection('quadrant_recipes').findOne({ _id: '0,0' })).value.worldId, initial.worldId);
	assert.equal(await connection.collection('quadrant_recipes').countDocuments(), 30);
	console.log('Development reset passed including concurrent confirmation, archive isolation, fresh discovery and restart.');
	console.log('HTTP checks passed: exact 9 then 3 requests, validation, read-only map, asset bytes, and full server restart persistence.');
} catch (error) {
	// Assertion messages contain only fixture data. Other driver failures are deliberately redacted.
	if (phase === 'browser') console.error(error.message.split('\n').slice(0, 6).join('\n'));
	console.error(error instanceof assert.AssertionError ? error.message : `HTTP integration failed during ${phase} (${error?.name || 'Error'}). Check MongoDB access, build output and ${base}.`);
	process.exitCode = 1;
} finally {
	await stop();
	if (connection) {
		try {
			if (connection.name === database && /^wwt_test_[a-f0-9]{24}$/.test(database)) await connection.dropDatabase();
		} finally { await connection.close(); }
	}
}
