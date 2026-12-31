import { dev } from '$app/env';
import { json } from '@sveltejs/kit';
import { apiError } from '#lib/server/api.js';
import { worldStore, resetWorld } from '#lib/server/world-runtime.js';
import type { RequestEvent, RequestHandler } from './$types';

function allowed({ request, url, getClientAddress }: RequestEvent) {
	// The private playtest host authenticates the path, peer and browser
	// origin before adding a process-only secret. Never ship it to the game.
	const secret = process.env.WWT_PLAYTEST_RESET_KEY;
	if (secret && request.headers.get('x-wwt-playtest-key') === secret) return true;
	return (dev || process.env.WWT_DEMO === '1')
		&& ['127.0.0.1', 'localhost', '[::1]'].includes(url.hostname)
		&& ['127.0.0.1', '::1', '::ffff:127.0.0.1'].includes(getClientAddress())
		&& !request.headers.has('origin') && !request.headers.has('sec-fetch-site')
		&& !request.headers.has('forwarded') && !request.headers.has('x-forwarded-for');
}

const headers = { 'cache-control': 'no-store' };

export const GET: RequestHandler = async (event) => {
	if (!allowed(event)) return new Response(null, { status: 404 });
	try {
		const store = await worldStore();
		const world = await store.getWorld();
		return json({ schemaVersion: 1, worldId: world?.id ?? null, recipes: (await store.totals()).recipes }, { headers });
	} catch (error) { return apiError(error); }
};

export const POST: RequestHandler = async (event) => {
	if (!allowed(event)) return new Response(null, { status: 404 });
	const expected = event.request.headers.get('x-wwt-world');
	if (!expected) return json({ error: { code: 'INVALID_REQUEST', message: 'Preview the server world first.' } }, { status: 400 });
	try {
		const next = await resetWorld(expected);
		if (!next) return json({ error: { code: 'WORLD_CHANGED', message: 'World changed. Review the current map before resetting.' } }, { status: 409 });
		return json(next, { headers });
	} catch (error) { return apiError(error); }
};
