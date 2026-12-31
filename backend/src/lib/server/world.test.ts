import { describe, expect, it } from 'vitest';
import { createHash } from 'node:crypto';
import { BIOMES, habitats, REGIONS, sectorValue, sectorLabel, coordinateKey, missingNeighborhood, neighborhood, QUADRANT_METERS, sampleTerrain, type Coordinate, type Recipe, type Site } from '../world.js';
import { acquire, viewport } from './world-service.js';
import type { WorldStore } from './world-store.js';
import type { WorldIdentity } from './models/world.js';
import { acquisition, readAcquisition, readLevel } from './validation.js';
import { inspect } from './diagnostics.js';
import { IntegrityError } from './integrity.js';
import { checkRecipe } from './contract.js';
import { assets, catalog, assetReference, markerAsset, markerBytes, frontierAssets } from './assets.js';
import { closedSides, createSite, frontierFeatures, frontierLayout, hasTown, sectorBiome, sectorHue, sectorMix } from './generator.js';

export function memoryStore(): WorldStore & { recipes: Map<string, Recipe>; sites: Map<string, Site> } {
	const recipes = new Map<string, Recipe>();
	const sites = new Map<string, Site>();
	let world: WorldIdentity | null = null;
	return {
		recipes, sites,
		async totals() {
			return { recipes: recipes.size, sites: sites.size, areaKm2: recipes.size * 0.64,
				placements: recipes.size, minX: null, maxX: null, minY: null, maxY: null, first: null, latest: null };
		},
		async getRecipe(p) { return structuredClone(recipes.get(coordinateKey(p)) ?? null); },
		async listRecipes(points) { return structuredClone(points.flatMap((p) => recipes.has(coordinateKey(p)) ? [recipes.get(coordinateKey(p))!] : [])); },
		async insertRecipe(recipe) {
			const key = coordinateKey(recipe.coordinate);
			if (!recipes.has(key)) recipes.set(key, structuredClone(recipe));
			return structuredClone(recipes.get(key)!);
		},
		async getSites(ids) { return structuredClone(ids.flatMap((id) => sites.has(id) ? [sites.get(id)!] : [])); },
		async insertSite(site) { if (!sites.has(site.id)) sites.set(site.id, structuredClone(site)); return structuredClone(sites.get(site.id)!); },
		async getWorld() { return structuredClone(world); },
		async insertWorld(candidate) { world ??= structuredClone(candidate); return structuredClone(world); }
	};
}

function equalSample(a: Recipe, b: Recipe, x: number, y: number) {
	const left = sampleTerrain(a, x, y), right = sampleTerrain(b, x, y);
	expect(left.elevation).toBeCloseTo(right.elevation, 10);
	for (const biome of BIOMES) expect(left.weights[biome]).toBeCloseTo(right.weights[biome], 10);
}
export function assertSeams(recipes: Recipe[]) {
	for (const a of recipes) for (const b of recipes) {
		if (b.coordinate.x === a.coordinate.x + 1 && b.coordinate.y === a.coordinate.y) {
			for (let i = 0; i <= 20; i++) equalSample(a, b, b.coordinate.x * QUADRANT_METERS, (a.coordinate.y + i / 20) * QUADRANT_METERS);
		}
		if (b.coordinate.y === a.coordinate.y + 1 && b.coordinate.x === a.coordinate.x) {
			for (let i = 0; i <= 20; i++) equalSample(a, b, (a.coordinate.x + i / 20) * QUADRANT_METERS, b.coordinate.y * QUADRANT_METERS);
		}
	}
}

describe('missing-coordinate acquisition', () => {
	it('raises new danger by two and fixes the origin at one', async () => {
		const store = memoryStore();
		const ring = await acquire(store, neighborhood({x: 0, y: 0}), 1);
		expect(ring.map(r => r.difficulty.level)).toEqual([3,3,3,3,1,3,3,3,3]);
		const [next, same] = await acquire(store, [{x: -2, y: 0}, {x: -1, y: 0}], 6);
		expect([next.difficulty.level, same.difficulty.level]).toEqual([8,3]);
		const [last] = await acquire(store, [{x: -3, y: 0}], 1_000_000);
		expect(last.difficulty.level).toBe(1_000_002);
		for (const [level, danger] of [[10,12], [11,13], [50,52], [100,102]]) {
			const [created] = await acquire(store, [{x: level, y: 1}], level);
			expect(created.difficulty.level).toBe(danger);
		}
		const legacy = structuredClone(next);
		legacy.difficulty = { level: 7, policy: 'discoverer-v3' };
		store.recipes.set('-2,0', legacy);
		expect(await acquire(store, [next.coordinate], 100)).toEqual([legacy]);
		legacy.difficulty = { level: 9, policy: 'discoverer-v2' };
		store.recipes.set('-2,0', legacy);
		expect(await acquire(store, [next.coordinate], 100)).toEqual([legacy]);
		last.traversal.obstacles = last.traversal.obstacles.length ? [] : ['south'];
		expect(() => checkRecipe(last,last.worldId,last.coordinate)).toThrow(IntegrityError);
	});
	it('keeps routes home through detours, including mixed generations of passes', () => {
		const directions = [[0,1],[1,0],[0,-1],[-1,0]];
		const names = ['north','east','south','west'];
		const counts = new Set<number>();
		const blocked = new Set<string>();
		for (const mixed of [false, true]) {
			const seen = new Set(['0,0']);
			const queue = [[0,0]];
			const old = (x: number,y: number) => mixed && (x*y % 3 !== 0 || y === -4);
			for (const [x,y] of queue) {
				const walls = closedSides('example', {x,y}, old(x,y));
				counts.add(walls.length);
				directions.forEach(([dx,dy],i) => {
					const a = x+dx, b = y+dy;
					const other = closedSides('example', {x:a,y:b}, old(a,b));
					const sealed = walls.includes(names[i]);
					const reverse = other.includes(names[(i+2)%4]);
					if (old(x,y) === old(a,b)) expect(sealed).toBe(reverse);
					if (!mixed && sealed && (x === 0 && dx === 0 || y === 0 && dy === 0) && x*dx+y*dy>0)
						blocked.add(names[i]);
					const key = a+','+b;
					if ((sealed && reverse) || Math.max(Math.abs(a), Math.abs(b))>30 || seen.has(key)) return;
					seen.add(key);
					queue.push([a,b]);
				});
			}
			expect(seen.size).toBe(61*61);
		}
		expect(blocked).toEqual(new Set(names));
		expect(counts).toEqual(new Set([0,1,2,3]));
	});
	it('averages known mixes, varies in both directions and keeps the center normalized', async () => {
		const [a, b] = await acquire(memoryStore(), [{ x: -1, y: -1 }, { x: 0, y: 0 }], 0);
		expect(a.difficulty.level).toBe(3);
		expect(a.terrain.biome).toBeDefined();
		a.terrain.mix = { meadow: 1, forest: 0, heath: 0, fen: 0 };
		b.terrain.mix = { meadow: 0, forest: 0, heath: 0, fen: 1 };
		expect(sectorMix([a, b], () => 0.5)).toEqual({ meadow: 0.5, forest: 0, heath: 0, fen: 0.5 });
		expect(sampleTerrain(a, -400, -400).weights.meadow).toBeCloseTo(1);
		const rolls = [0, 0.5, 0.5, 1];
		expect(sectorMix([a, b], () => rolls.shift()!)).toEqual({ meadow: 0.3, forest: 0, heath: 0, fen: 0.7 });
		b.terrain.mix.fen = 0.7;
		expect(() => checkRecipe(b, b.worldId, b.coordinate)).toThrow(IntegrityError);
	});
	it('preserves frontier-v1 and seeds from a diagonal neighbor without including distant records', async () => {
		const store = memoryStore();
		const [old, far] = await acquire(store, [{ x: -1, y: -1 }, { x: 2, y: 2 }], 23);
		Object.assign(old.placements[0], { x:400, y:400 });
		old.contentVersion = 'frontier-v1';
		old.difficulty.policy = 'discoverer-v1';
		old.traversal = { policy: 'open-ground-v1', obstacles: [] };
		old.npcs = ['mira'];
		old.quests = ['wolf-bounty'];
		old.enemies = ['ember', 'fang'];
		old.assets = [assetReference];
		old.features = frontierFeatures(0, true, false);
		delete old.terrain.mix;
		delete old.terrain.biome;
		delete old.terrain.hueShift;
		delete old.terrain.regions;
		store.recipes.set('-1,-1', structuredClone(old));
		expect(sectorMix([old], () => 0.5).meadow).toBeCloseTo(sampleTerrain(old, -400, -400).weights.meadow);
		const [next, same] = await acquire(store, [{ x: 0, y: 0 }, old.coordinate], 0);
		expect(same).toEqual(old);
		expect(next.features!.some((f) => f.kind === 'bank')).toBe(true);
		assertSeams([old, next]);
		Object.assign(far, frontierLayout(0, false, false, true, 7));
		far.terrain.biome = 7;
		store.recipes.set('2,2', far);
		const [adjacent] = await acquire(store, [{ x: 3, y: 3 }]);
		expect(adjacent.terrain.biome).toBeGreaterThanOrEqual(2.75);
	});
	it('locks first discovery including neighbors and retains legacy recipes', async () => {
		const store = memoryStore();
		const [old] = await acquire(store, [{ x: 0, y: 0 }]);
		const legacy = { ...old, traversal: { policy: 'open-ground-v1' as const, obstacles: [] }, contentVersion: 'prototype-v1' as const,
			difficulty: { level: 1, policy: 'fixed-prototype' as const }, npcs: [], enemies: [], quests: [] };
		delete legacy.features;
		delete legacy.terrain.mix;
		delete legacy.terrain.biome;
		delete legacy.terrain.hueShift;
		delete legacy.terrain.regions;
		legacy.assets = [assetReference];
		for (const site of legacy.terrain.sites) {
			if (site.biome === 'fen') {
				site.biome = 'forest';
				store.sites.get(site.id)!.biome = 'forest';
			}
		}
		store.recipes.set('0,0', structuredClone(legacy));
		const points = neighborhood({ x: 0, y: 0 });
		const result = await acquire(store, points, 34);
		expect(result[4]).toEqual(legacy);
		for (const r of result.filter((r) => r.id !== old.id)) {
			expect(r.difficulty).toEqual({ level: 36, policy: 'discoverer-v4' });
			expect(r.features?.some((f) => f.kind === 'arch')).toBe(false);
		}
		expect(await acquire(store, points, 100_000)).toEqual(result);
		assertSeams(result);
	});
	it('covers signed road networks within two inward crossings and validates both layouts', async () => {
		const center = { x: 0, y: 0 };
		expect(hasTown(center, 'roads')).toBe(true);
		for (let x = -9; x <= 9; x++) for (let y = -9; y <= 9; y++) {
			const p = { x, y };
			if ((Math.abs(x) + Math.abs(y)) % 3 === 2) expect(hasTown(p, 'roads')).toBe(true);
			if (hasTown(p, 'roads')) continue;
			const walls = closedSides('roads', p);
			expect((x && !walls.includes(x > 0 ? 'west' : 'east')) ||
				(y && !walls.includes(y > 0 ? 'south' : 'north'))).toBeTruthy();
		}
		const point = { x: 1, y: -2 };
		const [r, start] = await acquire(memoryStore(), [point, center]);
		expect(hasTown({ x: 3, y: 0 }, 'roads', [{ ...r, coordinate: { x: 2, y: 0 }, npcs: ['scout'] }])).toBe(true);
		for (const town of [true, false]) for (const rare of [true, false]) for (const plan of [0, 1, 2]) {
			Object.assign(r, frontierLayout(plan, rare, town, true, r.terrain.biome));
			for (const f of r.features!) {
				f.x += r.placements[0].x - 400;
				f.y += r.placements[0].y - 400;
			}
			checkRecipe(r, r.worldId, point);
			expect(r.assets.some(a => a.id === 'bank')).toBe(town);
			expect(r.features!.some(f => f.kind === 'merchant')).toBe(town);
			expect(r.features!.some(f => f.kind === 'arch')).toBe(false);
		}
		Object.assign(start, frontierLayout(0, false, false, true, 0));
		expect(() => checkRecipe(start, start.worldId, center)).toThrow(IntegrityError);
	});
	it('averages scalar neighbors with signed variation, keeps origin pure and selects just their packs', async () => {
		const [a,b] = await acquire(memoryStore(), [{x: 0,y: 0},{x: 1,y: 1}]);
		expect(a.terrain.biome).toBe(0);
		expect(a.terrain.hueShift).toBe(0);
		expect(Number.isInteger(b.terrain.hueShift)).toBe(true);
		expect(Math.abs(b.terrain.hueShift!)).toBeGreaterThanOrEqual(16);
		expect(b.traversal.policy).toBe('mountain-passes-v3');
		const marker = b.placements[0];
		expect(Math.hypot(marker.x-400,marker.y-400)).toBeGreaterThanOrEqual(56);
		const moved = structuredClone(b);
		moved.placements[0].x += 16;
		expect(() => checkRecipe(moved, b.worldId, b.coordinate)).toThrow(IntegrityError);
		const draws = [0, .51, .9];
		expect(sectorBiome({ x: 1, y: 1 },[a],() => draws.shift()!)).toBe(3.4);
		expect(sectorHue({ x: 1, y: 1 },[a],() => 0)).toBe(-32);
		expect(sectorHue({ x: 1, y: 1 },[a],() => .999)).toBe(32);
		const copy = structuredClone(b);
		delete copy.terrain.hueShift;
		checkRecipe(copy, copy.worldId, copy.coordinate);
		for (const hue of [-33, 1.5, 33]) {
			copy.terrain.hueShift = hue;
			expect(() => checkRecipe(copy, copy.worldId, copy.coordinate)).toThrow(IntegrityError);
		}
		const p = {x: 3, y: 1};
		b.terrain.biome = 5;
		expect(sectorBiome(p,[a,b],() => .5)).toBe(2.5);
		expect(sectorLabel({ ...a, terrain: { ...a.terrain, biome: 1.25 } })).toBe('forest 75% · desert 25%');
		expect(sectorBiome(p,[a,b],() => .4)).toBeLessThan(2.5);
		expect(sectorBiome(p,[a,b],() => .6)).toBeGreaterThan(2.5);
		expect(sectorBiome(p,[a],() => 0)).toBe(0);
		for (const biome of [0, .25, 1, 1.75, 2, 3, 4, 5, 6, 6.5, 7]) {
			b.terrain.biome = biome;
			Object.assign(b, frontierLayout(0,false,false,true,biome));
			checkRecipe(b,b.worldId,b.coordinate);
			expect(b.assets.filter(ref => ref.id.startsWith('fauna-')).map(ref => ref.id))
				.toEqual(habitats(biome).map(key => 'fauna-' + key));
			expect(b.enemies.length).toBe(7 + 32 * habitats(biome).length);
		}
		for (const value of [-.4,7.1,NaN,undefined]) {
			b.terrain.biome = value;
			expect(() => checkRecipe(b,b.worldId,b.coordinate)).toThrow(IntegrityError);
		}
	});
	it('keeps legacy regional shares immutable and projects the dominant habitat', async () => {
		const [a] = await acquire(memoryStore(), [{x: 2,y: -3}]);
		Object.assign(a, frontierLayout(1,false,true,true));
		Object.assign(a.placements[0], { x:400, y:400 });
		a.contentVersion = 'frontier-v5';
		a.difficulty.policy = 'discoverer-v1';
		a.traversal = { policy: 'open-ground-v1', obstacles: [] };
		delete a.terrain.biome;
		delete a.terrain.hueShift;
		a.terrain.mix = {meadow:1, forest:0, heath:0, fen:0};
		a.terrain.regions = {meadow:.1,forest:.2,marsh:0,lava:.7,ice:0,desert:0,rocky:0,ruins:0};
		checkRecipe(a,a.worldId,a.coordinate);
		expect(sectorValue(a)).toBe(REGIONS.indexOf('lava'));
		a.terrain.regions.lava += .02;
		expect(() => checkRecipe(a,a.worldId,a.coordinate)).toThrow(IntegrityError);
	});
	it('pins wildlife for fresh sectors and accepts original v2 and v3 encounters unchanged', async () => {
		const [recipe] = await acquire(memoryStore(), [{ x: 0, y: 0 }]);
		expect(recipe.enemies.slice(0,7)).toEqual(['ember', 'fang', 'rime', 'jack', 'hart', 'kite', 'toad']);
		expect(recipe.assets[3].id).toBe('enemies');
		const old = structuredClone(recipe);
		expect(old.quests.pop()).toBe('lamp-wick');
		old.contentVersion = 'frontier-v4';
		old.features = frontierLayout(0, old.features!.some(f => f.kind === 'relic'), true).features;
		old.difficulty.policy = 'discoverer-v1';
		old.traversal = { policy: 'open-ground-v1', obstacles: [] };
		delete old.terrain.biome;
		delete old.terrain.hueShift;
		delete old.terrain.regions;
		old.enemies = old.enemies.slice(0,7);
		old.terrain.mix = {meadow:1,forest:0,heath:0,fen:0};
		old.assets = old.assets.filter(a => !['regions','bestiary'].includes(a.id) && !a.id.startsWith('fauna-'));
		checkRecipe(old, old.worldId, old.coordinate);
		old.contentVersion = 'frontier-v3';
		old.features = frontierFeatures(0, false);
		old.npcs = ['mira'];
		old.quests = ['wolf-bounty'];
		old.enemies = ['ember','fang','rime'];
		old.assets = frontierAssets(false);
		checkRecipe(old, old.worldId, old.coordinate);
		old.contentVersion = 'frontier-v2';
		old.enemies.pop();
		old.assets.splice(3, 1);
		checkRecipe(old, old.worldId, old.coordinate);
		recipe.assets.splice(3, 1);
		expect(() => checkRecipe(recipe, recipe.worldId, recipe.coordinate)).toThrow(IntegrityError);
	});
	it('validates every settlement variant and refuses a moved building on the shrine', async () => {
		const [r] = await acquire(memoryStore(), [{ x: 0, y: 0 }]);
		for (const plan of [0, 1, 2]) for (const rare of [false, true]) {
			Object.assign(r, frontierLayout(plan, rare, true, true, r.terrain.biome));
			expect(assets.required([r]).some((a) => a.id === 'sun-dais')).toBe(rare);
			checkRecipe(r, r.worldId, r.coordinate);
			const lots = r.features!.filter(f => f.kind === 'cottage');
			for (const a of lots) for (const b of lots) if (a !== b) {
				expect(Math.hypot(a.x - b.x, a.y - b.y)).toBeGreaterThanOrEqual(14);
			}
			const old = structuredClone(r);
			old.traversal.policy = 'mountain-passes-v1';
			old.features = frontierLayout(plan, rare, true, true, 0, false).features;
			checkRecipe(old, old.worldId, old.coordinate);
			r.features![0].x = r.features![0].y = 400;
			expect(() => checkRecipe(r, r.worldId, r.coordinate)).toThrow(IntegrityError);
		}
	});
	it('plans exactly three eastern coordinates after moving east', () => {
		const owned = new Set(neighborhood({ x: 0, y: 0 }).map(coordinateKey));
		expect(missingNeighborhood({ x: 1, y: 0 }, owned)).toEqual([{ x: 2, y: -1 }, { x: 2, y: 0 }, { x: 2, y: 1 }]);
		expect(missingNeighborhood({ x: 0, y: 0 }, owned)).toEqual([]);
	});
	it('returns exactly requested recipes, including negative coordinates, without expanding them', async () => {
		const store = memoryStore();
		const points = [{ x: -2, y: -1 }, { x: -2, y: 0 }, { x: -2, y: 1 }];
		const first = await acquire(store, points);
		expect(first.map((r) => r.coordinate)).toEqual(points);
		expect(store.recipes.size).toBe(3);
		expect(await acquire(store, points)).toEqual(first);
	});
	it('initial neighborhood has the expected nine coordinates', async () => {
		const points = neighborhood({ x: -1, y: -1 });
		expect(new Set(points.map(coordinateKey))).toEqual(new Set(['-2,-2', '-1,-2', '0,-2', '-2,-1', '-1,-1', '0,-1', '-2,0', '-1,0', '0,0']));
		expect((await acquire(memoryStore(), points)).length).toBe(9);
	});
	it('overlapping concurrent requests converge without modifying existing recipes', async () => {
		const store = memoryStore();
		const [a, b] = await Promise.all([acquire(store, neighborhood({ x: 0, y: 0 }), 4), acquire(store, neighborhood({ x: 1, y: 0 }), 22)]);
		for (const recipe of a) {
			const overlap = b.find((other) => other.id === recipe.id);
			if (overlap) expect(overlap).toEqual(recipe);
		}
		expect(store.recipes.size).toBe(12);
		assertSeams([...store.recipes.values()]);
	});
	it('inspection does not create recipes, sites, or world identity', async () => {
		const store = memoryStore();
		expect(await store.listRecipes(viewport({ x: 0, y: 0 }, 2))).toEqual([]);
		expect(await store.getRecipe({ x: 0, y: 0 })).toBeNull();
		expect(await store.getWorld()).toBeNull();
		expect(store.sites.size).toBe(0);
	});
	it('retries an interrupted acquisition without changing previously persisted boundary data', async () => {
		const store = memoryStore();
		const insert = store.insertRecipe;
		store.insertRecipe = async () => { throw new Error('interrupted'); };
		await expect(acquire(store, [{ x: 0, y: 0 }])).rejects.toThrow('interrupted');
		const sites = structuredClone([...store.sites.values()]);
		store.insertRecipe = insert;
		await acquire(store, [{ x: 0, y: 0 }]);
		expect([...store.sites.values()]).toEqual(sites);
	});
});

describe('boundary continuity', () => {
	for (const reverse of [false, true]) it(`honors all existing neighbors and corners (${reverse ? 'reverse' : 'forward'} discovery)`, async () => {
		const store = memoryStore();
		const neighbors = neighborhood({ x: 0, y: 0 }).filter((p) => p.x || p.y);
		if (reverse) neighbors.reverse();
		await acquire(store, neighbors);
		const before = structuredClone([...store.recipes.values()]);
		const [center] = await acquire(store, [{ x: 0, y: 0 }]);
		for (const old of before) expect(await store.getRecipe(old.coordinate)).toEqual(old);
		assertSeams([...store.recipes.values()]);
		for (const point of [{ x: -1, y: -1 }, { x: 1, y: -1 }, { x: -1, y: 1 }, { x: 1, y: 1 }]) {
			const diagonal = (await store.getRecipe(point))!;
			equalSample(center, diagonal, point.x > 0 ? 800 : 0, point.y > 0 ? 800 : 0);
		}
		expect(center.traversal.obstacles).toEqual([]);
		expect(center.placements.every((p) => !p.blocking)).toBe(true);
	});
	it('uses reproducible evaluation of stored fields and normalized categorical weights', async () => {
		const [recipe] = await acquire(memoryStore(), [{ x: -1, y: -1 }]);
		for (let i = 0; i < 20; i++) {
			const x = -800 + i * 40, y = -800 + i * 40;
			const sample = sampleTerrain(recipe, x, y);
			expect(sample).toEqual(sampleTerrain(JSON.parse(JSON.stringify(recipe)), x, y));
			expect(Object.values(sample.weights).reduce((a, b) => a + b, 0)).toBeCloseTo(1, 12);
			expect(sample.elevation).toBeGreaterThanOrEqual(0);
			expect(sample.elevation).toBeLessThanOrEqual(8);
		}
	});
	it('includes a rare biome and weighted selection', () => {
		expect(createSite({ x: 0, y: 0 }, () => 0.1).biome).toBe('meadow');
		expect(createSite({ x: 0, y: 0 }, () => 0.6).biome).toBe('forest');
		expect(createSite({ x: 0, y: 0 }, () => 0.85).biome).toBe('fen');
		expect(createSite({ x: 0, y: 0 }, () => 0.99).biome).toBe('heath');
	});
});

describe('request validation and assets', () => {
	it('bounds the discoverer header and leaves request coordinates unchanged', () => {
		expect(readLevel(new Headers())).toBe(1);
		expect(readLevel(new Headers({ 'X-WWT-Level': '100' }))).toBe(100);
		expect(readLevel(new Headers({ 'X-WWT-Level': '0' }))).toBe(0);
		for (const level of [101, 1000, 10_000, 100_000, 1_000_000]) {
			expect(readLevel(new Headers({ 'X-WWT-Level': String(level) }))).toBe(level);
		}
		for (const value of ['00', '1000001', '0101', '1e2', '-3', '2.5', '1,2', '']) {
			expect(() => readLevel(new Headers({ 'X-WWT-Level': value }))).toThrow();
		}
	});
	it.each([{}, [], { coordinates: [] }, { coordinates: Array(10).fill({ x: 0, y: 0 }) }, { coordinates: [{ x: 0, y: 0 }, { x: 0, y: 0 }] }, { coordinates: [{ x: '0', y: 0 }] }, { coordinates: [{ x: 0.5, y: 0 }] }, { coordinates: [{ x: 1_000_001, y: 0 }] }, { coordinates: [{ x: NaN, y: 0 }] }, { coordinates: [{ x: 0, y: 0 }], level: 500 }])('rejects malformed/excessive input: %j', (body) => {
		expect(() => acquisition(body)).toThrow();
	});
	it('rejects oversized bodies and malformed JSON before database access', async () => {
		for (const body of ['{', ' '.repeat(4097)]) {
			await expect(readAcquisition(new Request('http://localhost', { method: 'POST', headers: { 'content-type': 'application/json' }, body }))).rejects.toThrow();
		}
	});
	it('asset references resolve to exact manifest bytes and hash', () => {
		expect(assetReference.sha256).toBe(createHash('sha256').update(markerBytes).digest('hex'));
		expect(markerAsset.bytes).toBe(markerBytes.length);
		expect(markerAsset.url).toBe(`/api/assets/${assetReference.id}/${assetReference.revision}`);
	});
});

describe('inspection, compatibility and integrity checks', () => {
	const center = { x: 0, y: 0 };
	it('clips to both coordinate limits and retains request order on mixed hits', async () => {
		const store = memoryStore();
		const far = { x: -1_000_000, y: 1_000_000 };
		expect(viewport(far, 1)).toHaveLength(4);
		const [saved] = await acquire(store, [far]);
		const points = [center, far, { x: 1_000_000, y: -1_000_000 }];
		const result = await acquire(store, points);
		expect(result.map((r) => r.coordinate)).toEqual(points);
		expect(result[1]).toEqual(saved);
		expect(store.recipes.size).toBe(3);
	});
	it('checks every adjoining pair once and leaves all storage intact', async () => {
		const store = memoryStore();
		expect((await inspect(store, center, 1)).report.status).toBe('insufficient');
		expect(await store.getWorld()).toBeNull();
		const recipes = await acquire(store, neighborhood(center));
		const snapshot = structuredClone(store.sites);
		expect((await inspect(store, center, 1)).report).toMatchObject({
			status: 'passed', edges: 12, corners: 8, samples: 212, issues: [], generated: 9, capacity: 9
		});
		expect(store.sites).toEqual(snapshot);
		expect([...store.recipes.values()]).toEqual(recipes);
	});
	it('detects both canonical and diagonal-only corner discrepancies', async () => {
		const store = memoryStore();
		await acquire(store, [center, { x: 1, y: 1 }]);
		const site = store.recipes.get('1,1')!.terrain.sites.find((s) => s.id === '2,2')!;
		site.elevation = site.elevation < 4 ? 8 : 0;
		site.biome = site.biome === 'forest' ? 'heath' : 'forest';
		const { report } = await inspect(store, center, 1);
		expect(report).toMatchObject({ status: 'failed', edges: 0, corners: 1, samples: 1 });
		expect(report.maxElevationDelta).toBeGreaterThan(report.tolerance);
		expect(report.maxWeightDelta).toBeGreaterThan(report.tolerance);
		expect(report.issues.map((i) => i.reason)).toContain('Corner mismatch');
		expect(report.issues).toHaveLength(2);
	});
	it('refuses to reseed a missing site even three quadrants away', async () => {
		const store = memoryStore();
		await acquire(store, [center]);
		store.sites.delete('4,0');
		const snapshot = structuredClone(store.sites);
		await expect(acquire(store, [{ x: 3, y: 0 }])).rejects.toThrow(IntegrityError);
		expect(store.sites).toEqual(snapshot);
		expect(store.recipes.size).toBe(1);
	});
	it('blocks generation with a missing identity or unsupported provider', async () => {
		const store = memoryStore();
		const first = await acquire(store, [center]);
		const world = (await store.getWorld())!;
		store.getWorld = async () => null;
		await expect(acquire(store, [{ x: 2, y: 0 }])).rejects.toThrow(IntegrityError);
		store.getWorld = async () => ({ ...world, boundaryVersion: 'future' } as unknown as WorldIdentity);
		await expect(acquire(store, [{ x: 2, y: 0 }])).rejects.toThrow(IntegrityError);
		expect(await acquire(store, [center])).toEqual(first);
	});
	it('isolates unsupported terrain and prevents malformed recipes from being served', async () => {
		const store = memoryStore();
		const [r] = await acquire(store, [center]);
		for (const mutate of [
			(copy: Recipe) => copy.terrain.sites.pop(),
			(copy: Recipe) => copy.terrain.sites.reverse(),
			(copy: Recipe) => copy.terrain.sites[0].x += 500,
			(copy: Recipe) => copy.placements[0].id = 'different',
			(copy: Recipe) => copy.id = 'different',
			(copy: Recipe) => copy.assets[0].sha256 = '0'.repeat(64),
			(copy: Recipe) => copy.placements[0].asset = { ...assetReference, revision: 2 }
		]) {
			const copy = structuredClone(r);
			mutate(copy);
			expect(() => checkRecipe(copy, r.worldId, center)).toThrow(IntegrityError);
		}
		store.recipes.get('0,0')!.terrain.radius = 999;
		const inspection = await inspect(store, center, 1);
		expect(inspection.recipes).toHaveLength(0);
		expect(inspection.report.status).toBe('failed');
		await expect(acquire(store, [center])).rejects.toThrow(IntegrityError);
	});
	it('matches the documented Godot terrain reference vector', async () => {
		const [recipe] = await acquire(memoryStore(), [center]);
		recipe.terrain.sites = [
			{ id: 'a', x: 0, y: 0, biome: 'meadow', elevation: 2 },
			{ id: 'b', x: 600, y: 0, biome: 'forest', elevation: 6 },
			{ id: 'c', x: 1000, y: 0, biome: 'heath', elevation: 8 }
		];
		const { weights, elevation } = sampleTerrain(recipe, 0, 0);
		expect(weights.meadow).toBeCloseTo(0.856331426843, 11);
		expect(weights.forest).toBeCloseTo(0.143668573157, 11);
		expect(weights.heath).toBe(0);
		expect(elevation).toBeCloseTo(2.574674292629, 11);
	});
	it('pins each revision independently and deduplicates by actual dependencies', async () => {
		const recipes = await acquire(memoryStore(), neighborhood(center));
		const rare = recipes.some((r) => r.features!.some((f) => f.kind === 'relic'));
		const ids = recipes.flatMap(r => frontierAssets(rare,true,true,true,true,r.terrain.biome).map(ref => ref.id));
		expect(assets.required(recipes).map((a) => a.id).sort()).toEqual([...new Set(ids)].sort());
		const bytes = Buffer.from(markerBytes);
		bytes[0] ^= 1;
		expect(() => catalog([{ manifest: markerAsset, bytes }])).toThrow(IntegrityError);
		const second = { ...markerAsset, revision: 2, url: '/api/assets/prototype-landmark/2' };
		const registry = catalog([markerAsset, second].map((manifest) => ({ manifest, bytes: markerBytes })));
		recipes[0].placements[0].asset = { ...assetReference, revision: 2 };
		recipes[0].assets = [assetReference];
		expect(() => registry.required(recipes)).toThrow('undeclared');
	});
});
