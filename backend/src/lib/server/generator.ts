import { randomBytes, randomUUID } from 'node:crypto';
import { BIOMES, INFLUENCE_RADIUS, QUADRANT_METERS, SITE_SPACING, coordinateKey, type Coordinate, type Recipe, type Site } from '../world.js';
import { assetReference } from './assets.js';

export const random = () => randomBytes(4).readUInt32BE() / 0x1_0000_0000;
export function createSite(cell: Coordinate, rng = random): Site {
	const roll = rng();
	return {
		id: coordinateKey(cell),
		x: (cell.x + 0.15 + rng() * 0.7) * SITE_SPACING,
		y: (cell.y + 0.15 + rng() * 0.7) * SITE_SPACING,
		biome: BIOMES[roll < 0.55 ? 0 : roll < 0.95 ? 1 : 2],
		elevation: rng() * 8
	};
}
/** All possible sites whose finite support intersects this quadrant, including its edges. */
export function siteCells(point: Coordinate): Coordinate[] {
	const minX = Math.floor((point.x * QUADRANT_METERS - INFLUENCE_RADIUS) / SITE_SPACING);
	const minY = Math.floor((point.y * QUADRANT_METERS - INFLUENCE_RADIUS) / SITE_SPACING);
	const maxX = Math.floor(((point.x + 1) * QUADRANT_METERS + INFLUENCE_RADIUS) / SITE_SPACING);
	const maxY = Math.floor(((point.y + 1) * QUADRANT_METERS + INFLUENCE_RADIUS) / SITE_SPACING);
	const cells: Coordinate[] = [];
	for (let y = minY; y <= maxY; y++) for (let x = minX; x <= maxX; x++) cells.push({ x, y });
	return cells;
}
export function createRecipe(point: Coordinate, worldId: string, sites: Site[]): Recipe {
	const id = `${worldId}:${coordinateKey(point)}`;
	return {
		schemaVersion: 1, id, worldId, coordinate: point,
		dimensions: { width: QUADRANT_METERS, height: QUADRANT_METERS, unit: 'meter' },
		seed: randomUUID(), generator: 'discovery-sites-v1', contentVersion: 'prototype-v1',
		createdAt: new Date().toISOString(), difficulty: { level: 1, policy: 'fixed-prototype' },
		terrain: { algorithm: 'compact-kernel-v1', radius: INFLUENCE_RADIUS,
			sites: [...sites].sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0) },
		placements: [{ id: `${id}:landmark:0`, kind: 'landmark', x: 400, y: 400, blocking: false, asset: assetReference }],
		traversal: { policy: 'open-ground-v1', obstacles: [] }, npcs: [], enemies: [], quests: [], assets: [assetReference]
	};
}
