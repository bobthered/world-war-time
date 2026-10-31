import { createHash } from 'node:crypto';
import type { AssetManifest } from '../world.js';

// A small original, immutable fixture. A new byte sequence requires a new revision.
export const markerBytes = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><path fill="#d6ad60" stroke="#51412c" stroke-width="3" d="M32 4 58 32 32 60 6 32Z"/><circle cx="32" cy="32" r="8" fill="#51412c"/></svg>\n');
export const markerAsset: AssetManifest = {
	id: 'prototype-landmark', revision: 1,
	sha256: createHash('sha256').update(markerBytes).digest('hex'),
	url: '/api/assets/prototype-landmark/1', mediaType: 'image/svg+xml', bytes: markerBytes.length
};
export const assetReference = { id: markerAsset.id, revision: markerAsset.revision, sha256: markerAsset.sha256 };
