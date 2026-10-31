import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { randomUUID, createHash } from 'node:crypto';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';

// Exercise the actual production server, with no writes to the user's world database.
const database = `wwt_test_${randomUUID().replaceAll('-', '').slice(0, 24)}`;
const base = 'http://127.0.0.1:43127';
let child;
let connection;
let phase = 'connecting to the isolated database';
async function start() {
	phase = 'starting the HTTP server';
	child = spawn(process.execPath, ['build'], {
		env: { ...process.env, MONGODB_DB: database, HOST: '127.0.0.1', PORT: '43127' }, stdio: 'pipe'
	});
	let logs = '';
	child.stdout.on('data', (chunk) => { logs += chunk; });
	child.stderr.on('data', () => {});
	for (let i = 0; i < 100; i++) {
		if (child.exitCode !== null) throw new Error('HTTP test server exited before startup; check port 43127.');
		if (logs.includes('Listening on')) return;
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
	await start();
	assert.equal((await request('/')).status, 200);
	assert.equal((await request('/world')).status, 200);
	assert.equal((await request('/api/quadrants/0/0')).status, 404);
	assert.equal((await connection.collection('quadrant_recipes').countDocuments()), 0);
	assert.equal((await connection.collection('boundary_sites').countDocuments()), 0);
	for (const body of ['{', ' '.repeat(4097), { coordinates: [] }, { coordinates: Array(10).fill({ x: 0, y: 0 }) }]) {
		assert.equal((await post(body)).status, 400);
	}
	assert.equal((await post({ coordinates: [{ x: 0, y: 0 }] }, { origin: 'https://not-this-server.example' })).status, 403);
	const coordinates = Array.from({ length: 9 }, (_, i) => ({ x: i % 3 - 1, y: Math.floor(i / 3) - 1 }));
	const response = await post({ coordinates });
	assert.equal(response.status, 200);
	const initial = await response.json();
	assert.deepEqual(initial.recipes.map((r) => r.coordinate), coordinates);
	const east = [{ x: 2, y: -1 }, { x: 2, y: 0 }, { x: 2, y: 1 }];
	const eastResponse = await post({ coordinates: east });
	assert.equal(eastResponse.status, 200);
	assert.deepEqual((await eastResponse.json()).recipes.map((r) => r.coordinate), east);
	assert.equal(await connection.collection('quadrant_recipes').countDocuments(), 12);
	const map = await request('/world');
	assert.equal(map.status, 200);
	assert.ok((await map.text()).includes('Inspect quadrant 0, 0'));
	assert.equal((await request('/world/0/0')).status, 200);
	assert.equal((await request('/api/quadrants?radius=5')).status, 400);
	const inspect = await (await request('/api/quadrants?x=0&y=0&radius=2')).json();
	assert.equal(inspect.quadrants.length, 12);
	const asset = initial.assets[0];
	const download = await request(asset.url);
	assert.equal(download.status, 200);
	const bytes = Buffer.from(await download.arrayBuffer());
	assert.equal(bytes.length, asset.bytes);
	assert.equal(createHash('sha256').update(bytes).digest('hex'), asset.sha256);
	assert.equal((await request('/api/assets/prototype-landmark/999')).status, 404);
	assert.equal(await connection.collection('quadrant_recipes').countDocuments(), 12);
	await stop();
	await start();
	assert.deepEqual(await (await post({ coordinates })).json(), initial);
	console.log('HTTP checks passed: exact 9 then 3 requests, validation, read-only map, asset bytes, and full server restart persistence.');
} catch (error) {
	// Assertion messages contain only fixture data. Other driver failures are deliberately redacted.
	console.error(error instanceof assert.AssertionError ? error.message : `HTTP integration failed during ${phase} (${error?.name || 'Error'}). Check Atlas access, build output, and port 43127.`);
	process.exitCode = 1;
} finally {
	await stop();
	if (connection) {
		try {
			if (connection.name === database && /^wwt_test_[a-f0-9]{24}$/.test(database)) await connection.dropDatabase();
		} finally { await connection.close(); }
	}
}
