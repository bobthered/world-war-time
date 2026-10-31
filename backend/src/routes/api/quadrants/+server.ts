import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { viewport } from '#lib/server/world-service.js';
import { InputError, queryInteger } from '#lib/server/validation.js';
import { apiError } from '#lib/server/api.js';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ url }) => {
	try {
		const center = { x: queryInteger(url.searchParams.get('x'), 0), y: queryInteger(url.searchParams.get('y'), 0) };
		const radius = queryInteger(url.searchParams.get('radius'), 2);
		if (radius < 0 || radius > 4) throw new InputError('Inspection radius must be 0 to 4.');
		const recipes = await (await worldStore()).listRecipes(viewport(center, radius));
		return json({ center, radius, quadrants: recipes.map(({ id, coordinate, generator, createdAt, difficulty }) => ({ id, coordinate, generator, createdAt, difficulty })) }, { headers: { 'cache-control': 'no-store' } });
	} catch (error) { return apiError(error); }
};
