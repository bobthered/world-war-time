import { json } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { identity } from '#lib/server/world-service.js';
import { apiError } from '#lib/server/api.js';

export async function GET({ request }: { request: Request }) {
	try {
		const world = await identity(await worldStore(request));
		return json({ schemaVersion: 1, worldId: world?.id ?? null, boundaryVersion: world?.boundaryVersion ?? null },
			{ headers: { 'cache-control': 'no-store' } });
	} catch (err) { return apiError(err); }
}
