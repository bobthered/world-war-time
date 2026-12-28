import { randomBytes, randomUUID } from 'node:crypto';
import { REGIONS, type RegionMix, BIOMES, INFLUENCE_RADIUS, QUADRANT_METERS, SITE_SPACING, coordinateKey, sampleTerrain,
	type Coordinate, type Feature, type Mix, type Recipe, type Site } from '../world.js';
import definitions from '../../../content/biomes-1.json';
import enemies from '../../../content/enemies-1.json';
import wildlife from '../../../content/wildlife-1.json';
import { assetReference, frontierAssets } from './assets.js';

export const random = () => randomBytes(4).readUInt32BE() / 0x1_0000_0000;
export function createSite(cell: Coordinate, rng = random): Site {
	const roll = rng();
	return {
		id: coordinateKey(cell),
		x: (cell.x + 0.15 + rng() * 0.7) * SITE_SPACING,
		y: (cell.y + 0.15 + rng() * 0.7) * SITE_SPACING,
		biome: roll < definitions.meadow.weight ? 'meadow' :
			roll < definitions.meadow.weight + definitions.forest.weight ? 'forest' :
			roll < 1 - definitions.heath.weight ? 'fen' : 'heath',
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
export function frontierFeatures(plan: number, rare: boolean, withBank = true): Feature[] {
	const lots = [[385, 410], [394, 412], [386, 419], [377, 410], [378, 419]];
	const houses = [[0, 1, 2], [0, 3], [0, 1, 3, 4]][plan];
	const features: Feature[] = houses.map((i) => ({
		key: 'house-' + i, kind: 'cottage', x: lots[i][0], y: lots[i][1]
	}));
	features.push({ key: 'gate', kind: 'arch', x: 411, y: [409, 414, 420][plan] },
		{ key: 'mira', kind: 'merchant', x: 395, y: 400 },
		{ key: 'fang', kind: 'wolf', x: 372, y: 394 });
	if (rare) features.push({ key: 'sunstone', kind: 'relic', x: 411, y: 425 });
	if (withBank) features.push({ key: 'bank', kind: 'bank', x: 406, y: 397 });
	return features;
}

export function sectorMix(known: Recipe[], rng = random): Mix {
	const sources = known.map((recipe) => {
		const { x, y } = recipe.coordinate;
		return recipe.terrain.mix ?? sampleTerrain(recipe, (x + 0.5) * QUADRANT_METERS, (y + 0.5) * QUADRANT_METERS).weights;
	});
	const mix: Mix = { meadow: 0, forest: 0, heath: 0, fen: 0 };
	let total = 0;
	for (const key of BIOMES) {
		const mean = sources.length ? sources.reduce((sum, m) => sum + m[key], 0) / sources.length : definitions[key].weight;
		mix[key] = Math.max(0, mean + (rng() * 2 - 1) * 0.20);
		total += mix[key];
	}
	// At most 4 * 0.20 can be removed from a normalized input.
	for (const key of BIOMES) mix[key] /= total;
	return mix;
}

// The eight landscape shares vary independently of the original four
// support weights. Older neighbors seed the closest pairs of habitats.
export function regionMix(known: Recipe[], rng = random): RegionMix {
	const sources = known.map((recipe) => {
		const { terrain, coordinate: p } = recipe;
		if (terrain.regions) return terrain.regions;
		const m = terrain.mix ?? sampleTerrain(recipe, (p.x + 0.5) * QUADRANT_METERS, (p.y + 0.5) * QUADRANT_METERS).weights;
		return { meadow: m.meadow / 2, desert: m.meadow / 2, forest: m.forest / 2, ruins: m.forest / 2,
			marsh: m.fen / 2, ice: m.fen / 2, rocky: m.heath / 2, lava: m.heath / 2 };
	});
	const mix = {} as RegionMix;
	let total = 0;
	for (const key of REGIONS) {
		const mean = sources.length ? sources.reduce((sum, m) => sum + m[key], 0) / sources.length : 1 / REGIONS.length;
		mix[key] = Math.max(0, mean + (2 * rng() - 1) * 0.105);
		total += mix[key];
	}
	for (const key of REGIONS) mix[key] /= total;
	return mix;
}

export function hasTown(point: Coordinate, rng = random) {
	return (point.x === 0 && point.y === 0) || rng() < 0.10;
}

export function frontierLayout(plan: number, rare: boolean, town: boolean, regions = false) {
	const features = frontierFeatures(plan, rare).filter(({ kind }) =>
		kind !== 'arch' && (town || kind === 'relic'));
	return {
		features,
		npcs: town ? ['mira', 'Nell', 'Orrin', 'Vale', 'runner', 'medic', 'miner', 'scout'] : ['scout'],
		quests: town ? ['wolf-bounty', 'satchel', 'patrol', ...(regions ? ['lamp-wick'] : [])] : [],
		enemies: [...Object.keys(enemies), ...Object.keys(wildlife)],
		assets: frontierAssets(rare, true, true, town, regions)
	};
}

export function createRecipe(point: Coordinate, worldId: string, sites: Site[], level = 1, known: Recipe[] = []): Recipe {
	const id = `${worldId}:${coordinateKey(point)}`;
	const rare = random() < 0.12;
	const plan = point.x === 0 && point.y === 0 ? 0 : Math.floor(random() * 3);
	return {
		schemaVersion: 1, id, worldId, coordinate: point,
		dimensions: { width: QUADRANT_METERS, height: QUADRANT_METERS, unit: 'meter' },
		seed: randomUUID(), generator: 'discovery-sites-v1', contentVersion: 'frontier-v5',
		createdAt: new Date().toISOString(), difficulty: { level, policy: 'discoverer-v1' },
		terrain: { algorithm: 'compact-kernel-v1', radius: INFLUENCE_RADIUS, mix: sectorMix(known), regions: regionMix(known),
			sites: [...sites].sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0) },
		placements: [{ id: `${id}:landmark:0`, kind: 'landmark', x: 400, y: 400, blocking: false, asset: assetReference }],
		traversal: { policy: 'open-ground-v1', obstacles: [] },
		...frontierLayout(plan, rare, hasTown(point), true)
	};
}
