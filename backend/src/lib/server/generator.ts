import { randomBytes, randomUUID } from 'node:crypto';
import { INFLUENCE_RADIUS, QUADRANT_METERS, SITE_SPACING, coordinateKey, type Coordinate, type Feature, type Recipe, type Site } from '../world.js';
import { assetReference } from './assets.js';

export const random = () => randomBytes(4).readUInt32BE() / 0x1_0000_0000;
export function createSite(cell: Coordinate, rng = random): Site {
	const roll = rng();
	return {
		id: coordinateKey(cell),
		x: (cell.x + 0.15 + rng() * 0.7) * SITE_SPACING,
		y: (cell.y + 0.15 + rng() * 0.7) * SITE_SPACING,
		biome: roll < 0.44 ? 'meadow' : roll < 0.79 ? 'forest' : roll < 0.95 ? 'fen' : 'heath',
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
// Coordinates are sector-local metres. Lots stay clear of both through roads,
// the shrine, pond, stream, starter grove and chest. Keep these v1 plans stable.
export function frontierFeatures(plan: number, rare: boolean): Feature[] {
	const lots = [[385, 410], [394, 412], [386, 419], [377, 410], [378, 419]];
	const houses = [[0, 1, 2], [0, 3], [0, 1, 3, 4]][plan];
	const features: Feature[] = houses.map((i) => ({
		key: 'house-' + i, kind: 'cottage', x: lots[i][0], y: lots[i][1]
	}));
	features.push({ key: 'gate', kind: 'arch', x: 411, y: [409, 414, 420][plan] },
		{ key: 'mira', kind: 'merchant', x: 395, y: 400 },
		{ key: 'fang', kind: 'wolf', x: 372, y: 394 });
	if (rare) features.push({ key: 'sunstone', kind: 'relic', x: 411, y: 425 });
	return features;
}

export function createRecipe(point: Coordinate, worldId: string, sites: Site[], level = 1): Recipe {
	const id = `${worldId}:${coordinateKey(point)}`;
	const plan = point.x === 0 && point.y === 0 ? 0 : Math.floor(random() * 3);
	return {
		schemaVersion: 1, id, worldId, coordinate: point,
		dimensions: { width: QUADRANT_METERS, height: QUADRANT_METERS, unit: 'meter' },
		seed: randomUUID(), generator: 'discovery-sites-v1', contentVersion: 'frontier-v1',
		createdAt: new Date().toISOString(), difficulty: { level, policy: 'discoverer-v1' },
		terrain: { algorithm: 'compact-kernel-v1', radius: INFLUENCE_RADIUS,
			sites: [...sites].sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0) },
		placements: [{ id: `${id}:landmark:0`, kind: 'landmark', x: 400, y: 400, blocking: false, asset: assetReference }],
		traversal: { policy: 'open-ground-v1', obstacles: [] },
		features: frontierFeatures(plan, random() < 0.12),
		npcs: ['mira'], enemies: ['ember', 'fang'], quests: ['wolf-bounty'], assets: [assetReference]
	};
}
