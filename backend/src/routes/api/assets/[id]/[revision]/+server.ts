import { assets } from '#lib/server/assets.js';
import { readAsset } from '#lib/server/models/asset-revision.js';
import { worldConnection } from '#lib/server/world-runtime.js';
import { apiError } from '#lib/server/api.js';
import type { RequestHandler } from './$types';
export const GET: RequestHandler = async ({ params }) => {
	const entry = assets.lookup(params.id, params.revision);
	if (!entry) return new Response('Asset revision not found', { status: 404 });
	let bytes: Buffer;
	try {
		// Older worlds can request a repair before the first post-upgrade acquisition.
		bytes = await readAsset(await worldConnection(), entry.manifest) ?? entry.bytes;
	} catch (error) { return apiError(error); }
	return new Response(new Uint8Array(bytes), { headers: {
		'content-type': entry.manifest.mediaType, 'content-length': String(entry.bytes.length),
		'cache-control': 'public, max-age=31536000, immutable', etag: `"${entry.manifest.sha256}"`,
		'x-content-type-options': 'nosniff'
	} });
};
