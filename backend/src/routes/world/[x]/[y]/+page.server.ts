import { checkRecipe } from '#lib/server/contract.js';
import { IntegrityError } from '#lib/server/integrity.js';
import { assets } from '#lib/server/assets.js';
import { sampleTerrain, QUADRANT_METERS } from '#lib/world.js';
import { error } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { InputError, queryInteger } from '#lib/server/validation.js';
import type { PageServerLoad } from './$types';
export const load: PageServerLoad = async ({ params }) => {
	let point;
	try { point = { x: queryInteger(params.x), y: queryInteger(params.y) }; }
	catch (err) { error(400, err instanceof InputError ? err.message : 'Invalid coordinate'); }
	let recipe;
	try {
		const store = await worldStore();
		recipe = await store.getRecipe(point);
		if (recipe) checkRecipe(recipe, (await store.getWorld())?.id ?? '', point);
	} catch (err) {
		if (err instanceof IntegrityError) error(409, err.message);
		error(503, 'World storage unavailable.');
	}
	if (!recipe) error(404, 'Quadrant not generated. Inspection never generates content.');
	const sample = sampleTerrain(recipe, (point.x + 0.5) * QUADRANT_METERS, (point.y + 0.5) * QUADRANT_METERS);
	return { recipe, sample, assets: assets.required([recipe]) };
};
