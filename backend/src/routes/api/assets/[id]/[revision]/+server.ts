import { markerAsset, markerBytes } from '#lib/server/assets.js';
import type { RequestHandler } from './$types';
export const GET: RequestHandler = ({ params }) => {
	if (params.id !== markerAsset.id || params.revision !== String(markerAsset.revision)) return new Response('Asset revision not found', { status: 404 });
	return new Response(new Uint8Array(markerBytes), { headers: {
		'content-type': markerAsset.mediaType, 'content-length': String(markerBytes.length),
		'cache-control': 'public, max-age=31536000, immutable', etag: `"${markerAsset.sha256}"`,
		'x-content-type-options': 'nosniff'
	} });
};
