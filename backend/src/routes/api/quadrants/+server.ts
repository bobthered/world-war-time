import { checkRecipe } from '#lib/server/contract.js';
import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { viewport } from '#lib/server/world-service.js';
import { areaQuery } from '#lib/server/validation.js';
import { apiError } from '#lib/server/api.js';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ request, url }) => {
	try {
		const { center, radius } = areaQuery(url.searchParams);
		const store = await worldStore(request);
		const recipes = await store.listRecipes(viewport(center, radius));
		if (recipes.length) {
			const world = await store.getWorld();
			for (const recipe of recipes) checkRecipe(recipe, world?.id ?? '', recipe.coordinate);
		}
		return json({ center, radius, quadrants: recipes.map(({ id, coordinate, generator, createdAt, difficulty }) => ({ id, coordinate, generator, createdAt, difficulty })) }, { headers: { 'cache-control': 'no-store' } });
	} catch (error) { return apiError(error); }
};
