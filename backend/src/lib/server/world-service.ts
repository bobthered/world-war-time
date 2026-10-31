import { randomUUID } from 'node:crypto';
import { coordinateKey, type Coordinate, type Recipe } from '../world.js';
import { acquisition } from './validation.js';
import { createRecipe, createSite, siteCells } from './generator.js';
import type { WorldStore } from './world-store.js';

export async function acquire(store: WorldStore, coordinates: Coordinate[]): Promise<Recipe[]> {
	// Validate even callers that don't pass through HTTP (including management actions).
	const points = acquisition({ coordinates });
	const result: Recipe[] = [];
	for (const point of points) {
		const existing = await store.getRecipe(point);
		if (existing) { result.push(existing); continue; }
		const world = await store.getWorld() ?? await store.insertWorld({ id: randomUUID(), boundaryVersion: 'discovery-sites-v1' });
		if (world.boundaryVersion !== 'discovery-sites-v1') throw new Error('Unsupported boundary format; generation stopped.');
		const cells = siteCells(point);
		const sites = new Map((await store.getSites(cells.map(coordinateKey))).map((site) => [site.id, site]));
		// Bounded parallel inserts; existing shared sites always win, even across processes.
		const missing = cells.filter((cell) => !sites.has(coordinateKey(cell)));
		for (let i = 0; i < missing.length; i += 8) {
			const created = await Promise.all(missing.slice(i, i + 8).map((cell) => store.insertSite(createSite(cell))));
			for (const site of created) sites.set(site.id, site);
		}
		// A recipe is inserted only after all its immutable boundary dependencies exist.
		result.push(await store.insertRecipe(createRecipe(point, world.id, [...sites.values()])));
	}
	return result;
}

export function viewport(center: Coordinate, radius: number) {
	const points: Coordinate[] = [];
	for (let y = center.y - radius; y <= center.y + radius; y++) {
		for (let x = center.x - radius; x <= center.x + radius; x++) points.push({ x, y });
	}
	return points;
}
