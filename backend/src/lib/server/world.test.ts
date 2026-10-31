import { describe, expect, it } from 'vitest';
import { createHash } from 'node:crypto';
import { BIOMES, coordinateKey, missingNeighborhood, neighborhood, QUADRANT_METERS, sampleTerrain, type Coordinate, type Recipe, type Site } from '../world.js';
import { acquire, viewport } from './world-service.js';
import type { WorldStore } from './world-store.js';
import type { WorldIdentity } from './models/world.js';
import { acquisition, readAcquisition } from './validation.js';
import { assetReference, markerAsset, markerBytes } from './assets.js';
import { createSite } from './generator.js';

export function memoryStore(): WorldStore & { recipes: Map<string, Recipe>; sites: Map<string, Site> } {
	const recipes = new Map<string, Recipe>();
	const sites = new Map<string, Site>();
	let world: WorldIdentity | null = null;
	return {
		recipes, sites,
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
		const [a, b] = await Promise.all([acquire(store, neighborhood({ x: 0, y: 0 })), acquire(store, neighborhood({ x: 1, y: 0 }))]);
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
		expect(createSite({ x: 0, y: 0 }, () => 0.99).biome).toBe('heath');
	});
});

describe('request validation and assets', () => {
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
