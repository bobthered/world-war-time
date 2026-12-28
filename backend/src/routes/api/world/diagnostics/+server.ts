import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { inspect } from '#lib/server/diagnostics.js';
import { areaQuery } from '#lib/server/validation.js';
import { apiError } from '#lib/server/api.js';
import type { RequestHandler } from './$types';

export const GET: RequestHandler = async ({ request, url }) => {
	try {
		const { center, radius } = areaQuery(url.searchParams);
		const { report } = await inspect(await worldStore(request), center, radius);
		return json(report, { headers: { 'cache-control': 'no-store' } });
	} catch (err) { return apiError(err); }
};
