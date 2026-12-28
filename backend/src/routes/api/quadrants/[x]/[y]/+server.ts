import { checkRecipe } from '#lib/server/contract.js';
import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { queryInteger } from '#lib/server/validation.js';
import { apiError } from '#lib/server/api.js';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ request, params }) => {
	try {
		const point = { x: queryInteger(params.x), y: queryInteger(params.y) };
		const store = await worldStore(request);
		const recipe = await store.getRecipe(point);
		if (recipe) checkRecipe(recipe, (await store.getWorld())?.id ?? '', point);
		return recipe ? json(recipe, { headers: { 'cache-control': 'no-store' } })
			: json({ error: { code: 'NOT_GENERATED', message: 'Quadrant has not been generated.' } }, { status: 404 });
	} catch (error) { return apiError(error); }
};
