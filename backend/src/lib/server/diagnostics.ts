import { BIOMES, coordinateKey, QUADRANT_METERS, sampleTerrain, type Coordinate, type Recipe } from '../world.js';
import { checkCanonical, checkRecipe } from './contract.js';
import { IntegrityError } from './integrity.js';
import { identity, viewport } from './world-service.js';
import type { WorldStore } from './world-store.js';

type Issue = { point: Coordinate; neighbor?: Coordinate; reason: string };
const tolerance = 1e-8;

// One orientation per pair, including diagonals even if both intervening tiles are empty.
const directions = [[1, 0], [0, 1], [1, 1], [-1, 1]] as const;

export function boundaries(recipes: Recipe[]) {
	const byKey = new Map(recipes.map((r) => [coordinateKey(r.coordinate), r]));
	const issues: Issue[] = [];
	let edges = 0, corners = 0, samples = 0, maxElevationDelta = 0, maxWeightDelta = 0;
	for (const recipe of recipes) {
		const point = recipe.coordinate;
		for (const [dx, dy] of directions) {
			const neighbor = { x: point.x + dx, y: point.y + dy };
			const other = byKey.get(coordinateKey(neighbor));
			if (!other) continue;
			const diagonal = dx !== 0 && dy !== 0;
			if (diagonal) corners++;
			else edges++;
			let worst = 0;
			for (let i = 0; i <= (diagonal ? 0 : 16); i++) {
				const x = (point.x + (dx ? Math.max(dx, 0) : i / 16)) * QUADRANT_METERS;
				const y = (point.y + (dy ? 1 : i / 16)) * QUADRANT_METERS;
				const a = sampleTerrain(recipe, x, y);
				const b = sampleTerrain(other, x, y);
				const height = Math.abs(a.elevation - b.elevation);
				const weight = Math.max(...BIOMES.map((k) => Math.abs(a.weights[k] - b.weights[k])));
				maxElevationDelta = Math.max(maxElevationDelta, height);
				maxWeightDelta = Math.max(maxWeightDelta, weight);
				worst = Math.max(worst, height, weight);
				samples++;
			}
			if (worst > tolerance) issues.push({ point, neighbor, reason: diagonal ? 'Corner mismatch' : 'Shared edge mismatch' });
		}
	}
	return { edges, corners, samples, tolerance, maxWeightDelta, maxElevationDelta, issues };
}

export async function inspect(store: WorldStore, center: Coordinate, radius: number) {
	const points = viewport(center, radius);
	const stored = await store.listRecipes(points);
	const world = await identity(store);
	const recipes: Recipe[] = [];
	const issues: Issue[] = [];
	for (const recipe of stored) {
		try {
			checkRecipe(recipe, world?.id ?? '', recipe.coordinate);
			recipes.push(recipe);
		} catch (err) {
			if (!(err instanceof IntegrityError)) throw err;
			issues.push({ point: recipe.coordinate, reason: err.message });
		}
	}
	const ids = new Set(recipes.flatMap((r) => r.terrain.sites.map((site) => site.id)));
	const sites = ids.size ? await store.getSites([...ids]) : [];
	const canonical = new Map(sites.map((s) => [s.id, s]));
	for (const recipe of recipes) {
		try { checkCanonical(recipe, canonical); }
		catch (err) {
			if (!(err instanceof IntegrityError)) throw err;
			issues.push({ point: recipe.coordinate, reason: err.message });
		}
	}
	const seams = boundaries(recipes);
	issues.push(...seams.issues);
	const report = {
		center, radius, worldId: world?.id ?? null, capacity: points.length, generated: stored.length,
		...seams, issues, status: issues.length ? 'failed' : seams.samples ? 'passed' : 'insufficient'
	};
	return { recipes, report };
}
