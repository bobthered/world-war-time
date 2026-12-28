import { randomUUID } from 'node:crypto';
import { COORDINATE_LIMIT, coordinateKey, type Coordinate, type Recipe } from '../world.js';
import { acquisition, discoveryLevel } from './validation.js';
import { createRecipe, createSite, siteCells } from './generator.js';
import { checkCanonicalSite, checkCanonical, checkRecipe, checkSite, checkWorld } from './contract.js';
import { ensure } from './integrity.js';
import type { WorldStore } from './world-store.js';

export async function identity(store: WorldStore) {
	const world = await store.getWorld();
	if (world) return world;
	const totals = await store.totals();
	if (!totals.recipes && !totals.sites) return null;
	// A concurrent first acquisition may have completed between these two reads.
	const concurrent = await store.getWorld();
	ensure(concurrent, 'World identity missing for existing records.');
	return concurrent;
}

export async function acquire(store: WorldStore, coordinates: Coordinate[], level = 1): Promise<Recipe[]> {
	discoveryLevel(level);
	const points = acquisition({ coordinates });
	const existing = await store.listRecipes(points);
	const world = await identity(store) ?? await store.insertWorld({ id: randomUUID(), boundaryVersion: 'discovery-sites-v1' });
	checkWorld(world.id);
	const result = new Map<string, Recipe>();
	for (const recipe of existing) {
		checkRecipe(recipe, world.id, recipe.coordinate);
		result.set(coordinateKey(recipe.coordinate), recipe);
	}
	const missing = points.filter((p) => !result.has(coordinateKey(p)));
	const ordered = () => points.map((p) => result.get(coordinateKey(p))!);
	if (!missing.length) return ordered();
	ensure(world.boundaryVersion === 'discovery-sites-v1', 'Unsupported boundary format.');

	// Each quadrant uses eight cells per axis, advancing two cells per quadrant.
	// Radius three covers every recipe that can share even one of these sites.
	const nearby = new Map<string, Coordinate>();
	for (const p of missing) for (const q of viewport(p, 3)) nearby.set(coordinateKey(q), q);
	const neighbors = await store.listRecipes([...nearby.values()]);
	const cells = new Map(missing.flatMap(siteCells).map((p) => [coordinateKey(p), p]));
	const sites = new Map((await store.getSites([...cells.keys()])).map((s) => [s.id, s]));
	for (const [id, site] of sites) checkSite(site, cells.get(id)!);
	for (const recipe of neighbors) {
		checkRecipe(recipe, world.id, recipe.coordinate);
		for (const s of recipe.terrain.sites) {
			if (cells.has(s.id)) checkCanonicalSite(s, sites);
		}
	}

	const unseeded = [...cells.values()].filter((p) => !sites.has(coordinateKey(p)));
	for (let i = 0; i < unseeded.length; i += 8) {
		await Promise.all(unseeded.slice(i, i + 8).map(async (cell) => {
			const winner = await store.insertSite(createSite(cell));
			checkSite(winner, cell);
			sites.set(winner.id, winner);
		}));
	}
	const known = new Map(neighbors.map((r) => [coordinateKey(r.coordinate), r]));
	for (const point of missing) {
		const support = siteCells(point).map((p) => sites.get(coordinateKey(p))!);
		const adjacent = viewport(point, 1).filter((p) => p.x !== point.x || p.y !== point.y)
			.flatMap((p) => known.get(coordinateKey(p)) ?? []);
		const candidate = createRecipe(point, world.id, support, level, adjacent, store.campaign);
		checkRecipe(candidate, world.id, point);
		const winner = await store.insertRecipe(candidate);
		checkRecipe(winner, world.id, point);
		checkCanonical(winner, sites);
		known.set(coordinateKey(point), winner);
		result.set(coordinateKey(point), winner);
	}
	return ordered();
}

export function viewport(center: Coordinate, radius: number) {
	const points: Coordinate[] = [];
	const min = (axis: number) => Math.max(-COORDINATE_LIMIT, axis - radius);
	const max = (axis: number) => Math.min(COORDINATE_LIMIT, axis + radius);
	for (let y = min(center.y); y <= max(center.y); y++) {
		for (let x = min(center.x); x <= max(center.x); x++) points.push({ x, y });
	}
	return points;
}
