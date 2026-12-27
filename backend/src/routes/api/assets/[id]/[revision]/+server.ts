import { assets } from '#lib/server/assets.js';
import type { RequestHandler } from './$types';
export const GET: RequestHandler = ({ params }) => {
	const entry = assets.lookup(params.id, params.revision);
	if (!entry) return new Response('Asset revision not found', { status: 404 });
	return new Response(new Uint8Array(entry.bytes), { headers: {
		'content-type': entry.manifest.mediaType, 'content-length': String(entry.bytes.length),
		'cache-control': 'public, max-age=31536000, immutable', etag: `"${entry.manifest.sha256}"`,
		'x-content-type-options': 'nosniff'
	} });
};
