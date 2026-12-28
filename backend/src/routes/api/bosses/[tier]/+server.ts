import { json } from '@sveltejs/kit';
import { apiError } from '#lib/server/api.js';
import { bossAt } from '#lib/server/bosses.js';
import { worldStore, brokenHours } from '#lib/server/world-runtime.js';
import { identity } from '#lib/server/world-service.js';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ request, params }) => {
	try {
		const world = await identity(await worldStore(request));
		if (!world) return json({ error: { code: 'NO_WORLD', message: 'Discover a sector first.' } }, { status: 404 });
		return json(bossAt(world.id, params.tier, brokenHours(request)), { headers: { 'cache-control': 'no-store' } });
	} catch (error) { return apiError(error); }
};
