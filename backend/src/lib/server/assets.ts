import { createHash } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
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

// Only reviewed files can enter the catalog. The request URL never becomes a file path.
const directory = existsSync('backend/content') ? 'backend/content' : 'content';
function published(id: string, revision: number, extension: 'glb' | 'json', sha256: string): Entry {
	const bytes = readFileSync(join(directory, `${id}-${revision}.${extension}`));
	const mediaType = extension === 'glb' ? 'model/gltf-binary' : 'application/json';
	return { bytes, manifest: { id, revision, sha256, mediaType, bytes: bytes.length, url: `/api/assets/${id}/${revision}` } };
}
const biomes = published('biomes', 1, 'json', '1c098ddd89e8c8cd3d5e2d1baa41593b8815762bf823750bfc616bc734a96598');
const bank = published('bank', 1, 'glb', '28c4e6e13b228fe269ae267797fea337475df919a20003549254f82d1a51a2de');
const dais = published('sun-dais', 1, 'glb', '2005dcd2799ecb03adc2fb24b6815ce7d8e200dc3e21c9bc1be03dc7789cf0c1');
const enemies = published('enemies', 1, 'json', '98083bbb8cbf07c13dd7eeb58b34397bc84c3c911463efc75f9491087aa39b5b');
const wildlife = published('wildlife', 1, 'json', 'd3198bbabfede85da58554217ae6f28686bc1b9073f8f04f02739cb757a4d591');
const regions = published('regions', 1, 'json', 'ad7eeb72c424c2674194749c9e44cc89a2ba1b53c4171bddcdfd9869b789b103');
export const assets = catalog([{ manifest: markerAsset, bytes: markerBytes }, biomes, bank, enemies, wildlife, dais, regions]);

export function frontierAssets(rare: boolean, includeEnemies = true, wild = false, town = true, withRegions = false): AssetRef[] {
	const entries = [biomes];
	if (town) entries.push(bank);
	if (includeEnemies) entries.push(enemies);
	if (wild) entries.push(wildlife);
	if (rare) entries.push(dais);
	if (withRegions) entries.push(regions);
	return [assetReference, ...entries.map(({ manifest: { id, revision, sha256 } }) => ({ id, revision, sha256 }))];
}
