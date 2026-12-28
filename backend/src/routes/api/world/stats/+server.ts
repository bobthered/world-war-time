import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { apiError } from '#lib/server/api.js';

export async function GET({ request }: { request: Request }) {
	try {
		return json(await (await worldStore(request)).totals(), { headers: { 'cache-control': 'no-store' } });
	} catch (err) { return apiError(err); }
}
