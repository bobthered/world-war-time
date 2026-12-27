import { createHash } from 'node:crypto';
import { ensure } from './integrity.js';
import type { AssetManifest, AssetRef, Recipe } from '../world.js';

// A small original, immutable fixture. A new byte sequence requires a new revision.
export const markerBytes = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><path fill="#d6ad60" stroke="#51412c" stroke-width="3" d="M32 4 58 32 32 60 6 32Z"/><circle cx="32" cy="32" r="8" fill="#51412c"/></svg>\n');
export const markerAsset: AssetManifest = {
	id: 'prototype-landmark', revision: 1,
	sha256: '115e34bb68193da3af00eb38a1df6f7176fa663a11d269200292208d3e298ba5',
	url: '/api/assets/prototype-landmark/1', mediaType: 'image/svg+xml', bytes: markerBytes.length
};
export const assetReference = { id: markerAsset.id, revision: markerAsset.revision, sha256: markerAsset.sha256 };

type Entry = { manifest: AssetManifest; bytes: Buffer };
export function catalog(entries: Entry[]) {
	const byRevision = new Map<string, Entry>();
	for (const entry of entries) {
		const { manifest, bytes } = entry;
		const key = manifest.id + '/' + manifest.revision;
		ensure(!byRevision.has(key) && manifest.url === '/api/assets/' + key, 'Invalid or duplicate asset revision.');
		ensure(bytes.length === manifest.bytes && createHash('sha256').update(bytes).digest('hex') === manifest.sha256,
			'Asset bytes differ from the pinned revision.');
		byRevision.set(key, entry);
	}
	function lookup(id: string, revision: string) {
		return byRevision.get(id + '/' + revision);
	}
	function resolve(ref: AssetRef) {
		const entry = lookup(ref.id, String(ref.revision));
		ensure(entry && entry.manifest.sha256 === ref.sha256, 'Missing asset revision or incompatible digest.');
		return entry.manifest;
	}
	return {
		lookup,
		manifest: entries.map(({ manifest }) => manifest),
		required(recipes: Recipe[]) {
			const assets = new Set<AssetManifest>();
			for (const recipe of recipes) {
				const listed = recipe.assets.map(resolve);
				for (const placement of recipe.placements) {
					ensure(listed.includes(resolve(placement.asset)), 'Placement uses an undeclared asset.');
				}
				for (const asset of listed) assets.add(asset);
			}
			return [...assets];
		}
	};
}

export const assets = catalog([{ manifest: markerAsset, bytes: markerBytes }]);
