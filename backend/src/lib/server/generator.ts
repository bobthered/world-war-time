import { climate, hoursFeatures } from './hours.js';
import { randomBytes, randomUUID } from 'node:crypto';
import { sectorValue, habitats, BIOMES, INFLUENCE_RADIUS, QUADRANT_METERS, SITE_SPACING, coordinateKey, sampleTerrain,
	type Coordinate, type Feature, type Mix, type Recipe, type Site } from '../world.js';
import definitions from '../../../content/biomes-1.json';
import bestiary from '../../../content/bestiary-1.json';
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

export function sectorBiome(point: Coordinate, known: Recipe[], rng = random): number {
	if (!point.x && !point.y) return 0;
	const mean = known.length ? known.reduce((total, recipe) => total + sectorValue(recipe), 0) / known.length
		: Math.max(Math.abs(point.x), Math.abs(point.y)) === 1 ? 0 : rng() * 7;
	const value = Math.max(0, Math.min(7, mean + (rng() * 2 - 1) * 1.65));
	// Avoid narrow slivers of secondary habitat. Keep four decimal places for stable readers.
	return Math.abs(Math.round(value) - value) < 0.20 ? Math.round(value) : Math.round(value * 10000) / 10000;
}

export function hasTown(point: Coordinate, rng = random) {
	return (point.x === 0 && point.y === 0) || rng() < 0.10;
}

export function frontierLayout(plan: number, rare: boolean, town: boolean, regions = false, biome?: number) {
	const features = frontierFeatures(plan, rare).filter(({ kind }) =>
		kind !== 'arch' && (town || kind === 'relic'));
	return {
		features,
		npcs: town ? ['mira', 'Nell', 'Orrin', 'Vale', 'runner', 'medic', 'miner', 'scout'] : ['scout'],
		quests: town ? ['wolf-bounty', 'satchel', 'patrol', ...(regions ? ['lamp-wick'] : [])] : [],
		enemies: [...Object.keys(enemies), ...Object.keys(wildlife),
			...(biome === undefined ? [] : habitats(biome).flatMap(key => bestiary[key].map(row => row.model)))],
		assets: frontierAssets(rare, true, true, town, regions, biome)
	};
}

export function createRecipe(point: Coordinate, worldId: string, sites: Site[], level = 1, known: Recipe[] = [], campaign = false): Recipe {
	const id = `${worldId}:${coordinateKey(point)}`;
	const biome = campaign ? climate(point, known, random) : sectorBiome(point, known);
	const rare = random() < 0.12;
	const plan = point.x === 0 && point.y === 0 ? 0 : Math.floor(random() * 3);
	const seed = randomUUID();
	const town = hasTown(point);
	const layout = frontierLayout(plan, rare, town, true, biome);
	if (campaign) {
		layout.features = hoursFeatures(point, seed, rare, town, biome);
		layout.assets = frontierAssets(rare, true, true, layout.features.some(f => f.kind === 'bank'), true, biome, true);
	}
	return {
		schemaVersion: 1, id, worldId, coordinate: point,
		dimensions: { width: QUADRANT_METERS, height: QUADRANT_METERS, unit: 'meter' },
		seed, generator: 'discovery-sites-v1', contentVersion: campaign ? 'frontier-v7' : 'frontier-v6',
		createdAt: new Date().toISOString(), difficulty: { level, policy: 'discoverer-v1' },
		terrain: { algorithm: 'compact-kernel-v1', radius: INFLUENCE_RADIUS, biome,
			sites: [...sites].sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0) },
		placements: [{ id: `${id}:landmark:0`, kind: 'landmark', x: 400, y: 400, blocking: false, asset: assetReference }],
		traversal: { policy: 'open-ground-v1', obstacles: [] },
		...layout
	};
}
