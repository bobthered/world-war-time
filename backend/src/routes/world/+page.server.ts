import { error } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { viewport } from '#lib/server/world-service.js';
import { InputError, queryInteger } from '#lib/server/validation.js';
import { COORDINATE_LIMIT, coordinateKey, missingNeighborhood, type Recipe } from '#lib/world.js';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ url }) => {
	let center;
	try { center = { x: queryInteger(url.searchParams.get('x'), 0), y: queryInteger(url.searchParams.get('y'), 0) }; }
	catch (err) { error(400, err instanceof InputError ? err.message : 'Invalid coordinates'); }
	let recipes: Recipe[] = [];
	let unavailable = false;
	try { recipes = await (await worldStore()).listRecipes(viewport(center, 2)); }
	catch { unavailable = true; }
	return {
		center, recipes, unavailable,
		missing: unavailable ? [] : missingNeighborhood(center, new Set(recipes.map((r) => coordinateKey(r.coordinate))))
			.filter((p) => Math.abs(p.x) <= COORDINATE_LIMIT && Math.abs(p.y) <= COORDINATE_LIMIT)
	};
};
