// Dedicated home-network host. Do not expose the management app or the repository.
import { createServer } from 'node:http';
import { once } from 'node:events';
import { randomBytes } from 'node:crypto';
import { gzipSync } from 'node:zlib';
import { readFileSync, writeFileSync, existsSync, mkdirSync, readdirSync } from 'node:fs';
import { networkInterfaces } from 'node:os';
import { execFile, spawn } from 'node:child_process';
import { promisify } from 'node:util';
import { fileURLToPath } from 'node:url';
import { resolve, join } from 'node:path';

const game = fileURLToPath(new URL('../../game/', import.meta.url));
const target = join(game, '.godot', 'playtest');
const keyFile = join(game, '.godot', 'playtest-key');
const mime = { html: 'text/html; charset=utf-8', js: 'text/javascript', png: 'image/png',
	wasm: 'application/wasm', pck: 'application/octet-stream' };
const readRoute = /^api\/(?:world(?:\/stats)?|assets(?:\/[a-z0-9-]+\/[1-9]\d*)?|bosses\/[1-9]\d*)$/;

function gameFiles() {
	const files = new Map();
	function add(name, path) {
		const raw = readFileSync(path);
		files.set(name, { raw, gzip: gzipSync(raw, { level: 5 }), type: mime[name.split('.').pop()] });
	}
	for (const name of readdirSync(target)) {
		if (/^index(?:\.audio(?:\.position)?\.worklet)?\.(?:html|wasm|js|pck)$/.test(name)) add(name, join(target,name));
	}
	for (const ext of ['wasm','pck','html','js']) {
		if (!files.has('index.' + ext)) throw Error('Incomplete Web export');
	}
	add('controls.js', join(game, 'web', 'controls.js'));
	add('icon.png', join(game, 'web', 'icon.png'));
	return files;
}

export async function exportGame() {
	const windows = 'C:/Program Files/Godot/Godot_v4.7.2-stable_win64_console.exe';
	const godot = process.env.GODOT || (existsSync(windows) ? windows : 'godot');
	mkdirSync(target, { recursive: true });
	const child = spawn(godot, ['--headless', '--path', game, '--export-release', 'Web', join(target,'index.html')],
		{ stdio: 'inherit', windowsHide: true });
	const [code] = await once(child, 'exit');
	if (code !== 0) throw Error('Web export failed');
}

function allowedClient(host) {
	if (host === '127.0.0.1') return ip => ip === host;
	const nic = Object.values(networkInterfaces()).flat().find(n => n.address === host && n.family === 'IPv4');
	if (!nic || !/^(?:10\.|192\.168\.|172\.(?:1[6-9]|2\d|3[01])\.)/.test(host)) {
		throw Error('Choose an assigned private IPv4 address or use loopback.');
	}
	const octets = host.split('.').map(Number);
	const mask = nic.netmask.split('.').map(Number);
	return ip => ip.split('.').every((part,i) => (Number(part) & mask[i]) === (octets[i] & mask[i]));
}

export async function startPlaytest({ host = '127.0.0.1', port = 43129, key, demo = false } = {}) {
	const allowed = allowedClient(host);
	let authority, origin;
	const prefix = '/' + key + '/';
	const secret = process.env.WWT_PLAYTEST_RESET_KEY = randomBytes(32).toString('hex');
	const adapter = demo ? await import('../build-browser/adapter-node.js') : await import('../build/adapter-node.js');
	const { handler } = demo ? await import('../build-browser/handler.js') : await import('../build/handler.js');
	let files = gameFiles();
	const server = createServer((req,res) => {
		res.setHeader('Referrer-Policy','no-referrer');
		res.setHeader('X-Content-Type-Options','nosniff');
		res.setHeader('Cache-Control','no-store');
		if (!allowed(req.socket.remoteAddress) || req.headers.host !== authority ||
			!req.url.startsWith(prefix)) return res.writeHead(404).end();
		if (req.headers.origin && req.headers.origin !== origin) return res.writeHead(403).end();
		const path = req.url.slice(prefix.length);
		const get = req.method === 'GET' || req.method === 'HEAD';
		const asset = get && files.get(path || 'index.html');
		if (asset) {
			const compressed = /\bgzip\b/.test(req.headers['accept-encoding']);
			const bytes = compressed ? asset.gzip : asset.raw;
			if (compressed) res.setHeader('Content-Encoding','gzip');
			res.writeHead(200, { 'Content-Type': asset.type, 'Content-Length': bytes.length, Vary: 'Accept-Encoding' });
			return res.end(req.method === 'HEAD' ? undefined : bytes);
		}
		const acquire = req.method === 'POST' && path === 'api/quadrants/acquire' && req.headers.origin === origin;
		const reset = path === 'api/development/reset' &&
			(req.method === 'GET' || (req.method === 'POST' && req.headers.origin === origin));
		delete req.headers['x-wwt-playtest-key'];
		if (reset) req.headers['x-wwt-playtest-key'] = secret;
		if (!reset && !acquire && !(get && readRoute.test(path))) return res.writeHead(404).end();
		// SvelteKit uses a build-time origin. Translate only after checking the browser origin.
		if (req.headers.origin) req.headers.origin = adapter.origin;
		req.url = '/' + path;
		handler(req,res,() => res.writeHead(404).end());
	});
	server.listen(port,host);
	await once(server,'listening');
	authority = host + ':' + server.address().port;
	origin = 'http://' + authority;
	return { server, url: origin + prefix, refresh: () => { files = gameFiles(); } };
}

async function publishedRevision() {
	const result = await promisify(execFile)('git', ['rev-parse','--verify','@{upstream}'], { cwd: game, windowsHide: true });
	return result.stdout.trim();
}

async function main() {
	const host = process.argv[2] || '127.0.0.1';
	allowedClient(host);
	let last = await publishedRevision().catch(() => '');
	await exportGame();
	if (!existsSync(keyFile)) writeFileSync(keyFile,randomBytes(18).toString('hex'),{ flag: 'wx' });
	const key = readFileSync(keyFile,'utf8').trim();
	if (!/^[a-f0-9]{36}$/.test(key)) throw Error('Invalid playtest key');
	const app = await startPlaytest({ host, key });
	console.log('Playtest ' + app.url);
	// A local push updates the tracking ref. Never pull or replace the developer's files.
	if (!last) return;
	let exporting = false;
	setInterval(async () => {
		if (exporting) return;
		exporting = true;
		try {
			const revision = await publishedRevision();
			if (last === revision) return;
			const head = await promisify(execFile)('git',['rev-parse','HEAD'], {cwd: game, windowsHide:true});
			if (head.stdout.trim() !== revision) return;
			await exportGame();
			app.refresh();
			last = revision;
			console.log('Game ready at ' + revision.slice(0,8));
		} catch (err) {
			console.error('Keeping previous game build.', err.message);
		} finally { exporting = false; }
	}, 15000);
}

if (resolve(process.argv[1] || '') === fileURLToPath(import.meta.url)) await main();
