import { createServer } from 'node:http';
import { once } from 'node:events';
import { MongoMemoryServer } from 'mongodb-memory-server-core';
import mongoose from 'mongoose';

// This opt-in process never loads .env. Override inherited settings before loading the app.
const mongo = await MongoMemoryServer.create({ binary: { version: '7.0.24' }, instance: { ip: '127.0.0.1' } });
process.env.MONGODB_URI = mongo.getUri();
process.env.MONGODB_DB = 'wwt_temporary_demo';
process.env.WWT_DEMO = '1';
const base = 'http://127.0.0.1:43128';
const server = createServer();
try {
	const { handler } = await import('../build-browser/handler.js');
	server.on('request', (req, res) => handler(req, res, () => {
		res.writeHead(404).end();
	}));
	server.listen(43128, '127.0.0.1');
	await once(server, 'listening');
	console.log('Temporary world at ' + base + '/world — Ctrl+C discards it.');
	if (process.argv.includes('--verify')) {
		const { exerciseAtlas } = await import('./atlas-browser.mjs');
		await exerciseAtlas(base, true);
	} else {
		await new Promise((resolve) => {
			process.once('SIGINT', resolve);
			process.once('SIGTERM', resolve);
		});
	}
} finally {
	server.close();
	server.closeAllConnections();
	try { await mongoose.disconnect(); }
	finally { await mongo.stop(); }
}
