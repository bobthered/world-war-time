import { json } from '@sveltejs/kit';
import { worldConnection, brokenHours } from '#lib/server/world-runtime.js';
import { mongoWorldStore } from '#lib/server/world-store.js';
import { publishAssets } from '#lib/server/models/asset-revision.js';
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
		const campaign = brokenHours(request);
		const db = await worldConnection();
		const recipes = await acquire(mongoWorldStore(db, campaign), coordinates, level);
		const required = assets.required(recipes);
		await publishAssets(db, required);
		return json({ schemaVersion: 1, worldId: recipes[0].worldId, recipes, assets: required }, { headers: { 'cache-control': 'no-store' } });
	} catch (error) { return apiError(error); }
};
