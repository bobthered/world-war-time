import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { acquire } from '#lib/server/world-service.js';
import { readAcquisition, readLevel } from '#lib/server/validation.js';
import { apiError } from '#lib/server/api.js';
import { assets } from '#lib/server/assets.js';
import type { RequestHandler } from './$types';

export const POST: RequestHandler = async ({ request, url }) => {
	// Native game clients omit Origin; browser requests must be same-origin.
	const origin = request.headers.get('origin');
	if (origin && origin !== url.origin) return json({ error: { code: 'FORBIDDEN', message: 'Cross-origin generation is forbidden.' } }, { status: 403 });
	try {
		const coordinates = await readAcquisition(request);
		const level = readLevel(request.headers);
		const recipes = await acquire(await worldStore(), coordinates, level);
		return json({ schemaVersion: 1, worldId: recipes[0].worldId, recipes, assets: assets.required(recipes) }, { headers: { 'cache-control': 'no-store' } });
	} catch (error) { return apiError(error); }
};
