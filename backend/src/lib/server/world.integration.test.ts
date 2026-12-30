import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import mongoose, { type Connection } from 'mongoose';
import { randomUUID } from 'node:crypto';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { mongoWorldStore } from './world-store.js';
import { worldModels } from './models/world.js';
import { publishAssets, readAsset } from './models/asset-revision.js';
import { assets } from './assets.js';
import { acquire, viewport } from './world-service.js';
import { BIOMES, coordinateKey, missingNeighborhood, neighborhood, sampleTerrain } from '../world.js';

const enabled = process.env.WWT_INTEGRATION === '1';
const database = `wwt_test_${randomUUID().replaceAll('-', '').slice(0, 24)}`;
let connection: Connection | undefined;

describe.skipIf(!enabled)('Atlas persistence (isolated temporary database)', () => {
	beforeAll(async () => {
		if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI before running integration tests.');
		try {
			connection = mongoose.createConnection(process.env.MONGODB_URI, {
				dbName: database, serverSelectionTimeoutMS: 10000, maxPoolSize: 5
			});
			await connection.asPromise();
		} catch { throw new Error('Atlas integration connection failed. Check credentials and network access.'); }
	}, 15000);
	afterAll(async () => {
		if (connection) {
			// Only this invocation's randomly named test database may be removed.
			try {
				if (connection.readyState === 1 && connection.name === database && /^wwt_test_[a-f0-9]{24}$/.test(database)) await connection.dropDatabase();
			} finally { await connection.close(); }
		}
	}, 15000);
	it('publishes each reviewed asset once and reads exact binary payloads', async () => {
		await Promise.all([publishAssets(connection!, assets.manifest), publishAssets(connection!, assets.manifest)]);
		expect(await connection!.collection('asset_revisions').countDocuments()).toBe(assets.manifest.length);
		for (const file of assets.manifest) {
			const payload = await readAsset(connection!, file);
			expect(payload?.equals(assets.lookup(file.id, String(file.revision))!.bytes)).toBe(true);
		}
	}, 30000);
	it('persists exact recipes, resolves overlap, keeps boundaries and rejects updates', async () => {
		const store = mongoWorldStore(connection!);
		expect(await store.listRecipes(viewport({ x: 0, y: 0 }, 2))).toEqual([]);
		expect(await store.getWorld()).toBeNull();
		const models = worldModels(connection!);
		expect(await models.sites.countDocuments()).toBe(0);
		const points = neighborhood({ x: 0, y: 0 });
		const [initial, simultaneous] = await Promise.all([acquire(store, points, 7), acquire(store, [...points].reverse(), 42)]);
		for (const r of initial) expect(r.coordinate.x || r.coordinate.y ? [11, 63] : [1]).toContain(r.difficulty.level);
		const savedRecipe = await models.quadrants.findById('-1,-1').lean();
		expect(savedRecipe?.value).toEqual(initial[0]);
		await expect(models.quadrants.create({ _id: '8,8', value: initial[0] })).rejects.toThrow();
		const invalid = structuredClone(initial[0]);
		invalid.terrain.sites[0].elevation = 99;
		await expect(new models.quadrants({ _id: '-1,-1', value: invalid }).validate()).rejects.toThrow();
		await expect(new models.sites({ _id: '9,9', value: {
			id: '9,9', x: '3800', y: 3800, elevation: 2, biome: 'forest'
		} }).validate()).rejects.toThrow();
		await expect(new models.world({ _id: 'world', value: {
			id: initial[0].worldId, boundaryVersion: 'unknown'
		} }).validate()).rejects.toThrow();
		for (const recipe of initial) expect(simultaneous.find((r) => r.id === recipe.id)).toEqual(recipe);
		const east = missingNeighborhood({ x: 1, y: 0 }, new Set(initial.map((r) => coordinateKey(r.coordinate))));
		expect(east.length).toBe(3);
		const added = await acquire(store, east, 65);
		expect(added.map((r) => r.difficulty.level)).toEqual([98, 98, 98]);
		expect(added.map((r) => r.coordinate)).toEqual(east);
		expect(await models.quadrants.countDocuments()).toBe(12);
		expect(await acquire(store, points)).toEqual(initial);
		const all = [...initial, ...added];
		for (const a of all) for (const b of all) {
			const dx = b.coordinate.x - a.coordinate.x, dy = b.coordinate.y - a.coordinate.y;
			if ((dx === 1 && dy === 0) || (dx === 0 && dy === 1)) {
				for (let i = 0; i <= 10; i++) {
					const x = dx ? b.coordinate.x * 800 : (a.coordinate.x + i / 10) * 800;
					const y = dy ? b.coordinate.y * 800 : (a.coordinate.y + i / 10) * 800;
					const sa = sampleTerrain(a, x, y), sb = sampleTerrain(b, x, y);
					expect(sa.elevation).toBeCloseTo(sb.elevation, 10);
					for (const biome of BIOMES) expect(sa.weights[biome]).toBeCloseTo(sb.weights[biome], 10);
				}
			}
		}
		await expect(models.quadrants.updateOne({ _id: '0,0' }, { $set: { value: {} } })).rejects.toThrow('insert-only');
		await expect(models.quadrants.findOneAndReplace({ _id: '0,0' }, { _id: '0,0', value: initial[0] })).rejects.toThrow('insert-only');
		await expect(models.quadrants.deleteMany({})).rejects.toThrow('insert-only');
		await expect(models.quadrants.bulkWrite([{ deleteOne: { filter: { _id: '0,0' } } }])).rejects.toThrow('insert-only');
		const saved = await models.quadrants.findById('0,0');
		await expect(saved!.save()).rejects.toThrow('insert-only');

		// Read in a fresh OS process with a new driver and no application cache.
		const child = `import mongoose from 'mongoose';
try {
 await mongoose.connect(process.env.MONGODB_URI, { dbName: process.env.WWT_TEST_DB, serverSelectionTimeoutMS: 10000 });
 const rows = await mongoose.connection.collection('quadrant_recipes').find({}).toArray();
 console.log(JSON.stringify(rows.map(r => r.value)));
 await mongoose.disconnect();
} catch { console.error('Isolated persistence read failed'); process.exit(1); }`;
		const { stdout } = await promisify(execFile)(process.execPath, ['--input-type=module', '-e', child], {
			env: { ...process.env, WWT_TEST_DB: database }, timeout: 20000, maxBuffer: 2_000_000
		});
		const reloaded = JSON.parse(stdout);
		for (const recipe of all) expect(reloaded.find((r: { id: string }) => r.id === recipe.id)).toEqual(recipe);
	}, 120000);
});
