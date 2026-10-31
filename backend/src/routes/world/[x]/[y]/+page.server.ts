import { error } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { InputError, queryInteger } from '#lib/server/validation.js';
import type { PageServerLoad } from './$types';
export const load: PageServerLoad = async ({ params }) => {
	let point;
	try { point = { x: queryInteger(params.x), y: queryInteger(params.y) }; }
	catch (err) { error(400, err instanceof InputError ? err.message : 'Invalid coordinate'); }
	let recipe;
	try { recipe = await (await worldStore()).getRecipe(point); }
	catch { error(503, 'World storage unavailable.'); }
	if (!recipe) error(404, 'Quadrant not generated. Inspection never generates content.');
	return { recipe };
};
