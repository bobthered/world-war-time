import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { queryInteger } from '#lib/server/validation.js';
import { apiError } from '#lib/server/api.js';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ params }) => {
	try {
		const point = { x: queryInteger(params.x), y: queryInteger(params.y) };
		const recipe = await (await worldStore()).getRecipe(point);
		return recipe ? json(recipe, { headers: { 'cache-control': 'no-store' } })
			: json({ error: { code: 'NOT_GENERATED', message: 'Quadrant has not been generated.' } }, { status: 404 });
	} catch (error) { return apiError(error); }
};
