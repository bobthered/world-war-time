import { randomBytes, randomUUID } from 'node:crypto';
import { COORDINATE_LIMIT, sectorValue, habitats, BIOMES, INFLUENCE_RADIUS, QUADRANT_METERS, SITE_SPACING, coordinateKey, sampleTerrain,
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
export function frontierFeatures(plan: number, rare: boolean, withBank = true, expanded = false): Feature[] {
	const lots = expanded
		? [[385, 410], [393, 426], [377, 422], [370, 410], [377, 423]]
		: [[385, 410], [394, 412], [386, 419], [377, 410], [378, 419]];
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
	// Near zero, half the original rolls clamped straight back to meadow.
	// Prefer a new dominant family, but allow repeats if all six draws overlap.
	const neighbors = known.map(sectorValue);
	let best = 0;
	let score = -1;
	for (let attempt = 0; attempt < 6; attempt++) {
		const value = Math.max(0, Math.min(7, mean + (rng() * 2 - 1) * 4.25));
		const candidate = Math.abs(Math.round(value) - value) < 0.20 ? Math.round(value) : Math.round(value * 10000) / 10000;
		const distance = Math.min(...neighbors.map(n => Math.abs(candidate - n)));
		if (distance >= 0.85 && neighbors.every(n => Math.round(n) !== Math.round(candidate))) return candidate;
		if (distance > score) {
			best = candidate;
			score = distance;
		}
	}
	return best;
}

export function sectorHue(point: Coordinate, known: Recipe[], rng = random): number {
	if (!point.x && !point.y) return 0;
	// Give adjacent cells visibly different casts even when both have the same palette.
	const shifts = known.map(r => r.terrain.hueShift ?? 0);
	let best = 0;
	let score = -1;
	for (let i = 0; i < 6; i++) {
		const roll = Math.floor(rng() * 34);
		const degrees = roll < 17 ? roll - 32 : roll - 1;
		const gap = Math.min(...shifts.map(n => Math.abs(degrees - n)));
		if (gap >= 15) return degrees;
		if (gap > score) {
			best = degrees;
			score = gap;
		}
	}
	return best;
}

// Each road step changes Manhattan distance by one. A winding trip out from
// Bellmarch therefore still crosses every settlement band. Cover detours where
// the road toward the next inner band is closed, including old wilderness gaps.
export function hasTown(point: Coordinate, world: string, known: Recipe[] = []) {
	const distance = Math.abs(point.x) + Math.abs(point.y);
	if (!distance || distance % 3 === 2) return true;
	const closed = closedSides(world, point);
	return !sides.some(([side, dx, dy]) => {
		if (closed.includes(side)) return false;
		const x = point.x + dx, y = point.y + dy;
		const inner = Math.abs(x) + Math.abs(y);
		if (inner >= distance) return false;
		const existing = known.find(r => r.coordinate.x === x && r.coordinate.y === y);
		if (!existing) return true;
		return existing.npcs?.includes('mira') || (inner !== 0 && inner % 3 !== 2);
	});
}

export function frontierLayout(plan: number, rare: boolean, town: boolean, regions = false, biome?: number, expanded = biome !== undefined) {
	const features = frontierFeatures(plan, rare, true, expanded).filter(({ kind }) =>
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

const sides = [['north', 0, 1], ['east', 1, 0], ['south', 0, -1], ['west', -1, 0]] as const;

// Shared edges are independent of acquisition order, even for concurrent inserts.
function routeHash(key: string) {
	let h = 2166136261;
	for (const c of key) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
	h = Math.imul(h ^ (h >>> 16), 0x45d9f3b);
	return (h ^ (h >>> 16)) >>> 0;
}

// Each non-origin sector keeps an edge that strictly reduces Manhattan distance.
function parent(world: string, p: Coordinate) {
	const horizontal = !p.y || (p.x && routeHash(world + ':' + coordinateKey(p)) % 2);
	return { x: p.x - (horizontal ? Math.sign(p.x) : 0), y: p.y - (horizontal ? 0 : Math.sign(p.y)) };
}

// Mirror Godot's jittered Voronoi sites. Never wall off a road post up to
// 300 m out from either shrine, including room for interaction and the ridge.
function siteOffset(p: Coordinate) {
	const mod = 2147483647;
	let n = ((p.x * 73856093 + p.y * 19349663 + 137) % mod + mod) % mod;
	n = ((n ^ (n >> 13)) * 48271) % mod;
	return { x: n % 273 - 136, y: Math.floor(n / 273) % 273 - 136 };
}

function safeRidge(a: Coordinate, b: Coordinate) {
	const dx = b.x - a.x, dy = b.y - a.y;
	const u = siteOffset(a), v = siteOffset(b);
	return Math.hypot(u.x - dx * 320, u.y - dy * 320) < Math.hypot(v.x + dx * 480, v.y + dy * 480) &&
		Math.hypot(v.x + dx * 320, v.y + dy * 320) < Math.hypot(u.x - dx * 480, u.y - dy * 480);
}

function legacyWall(world: string, a: Coordinate, b: Coordinate) {
	if (coordinateKey(parent(world, a)) === coordinateKey(b) ||
		coordinateKey(parent(world, b)) === coordinateKey(a)) return false;
	const edge = [coordinateKey(a), coordinateKey(b)].sort().join('/');
	return routeHash(world + ':' + edge) % 100 >= 19 && safeRidge(a, b);
}

// Reroute some of the four infinitely straight trunk roads around the next
// ridge. Use an existing parallel road so even two old sectors can carry the
// middle leg. Both new endpoints reserve their turn onto that road.
function bypass(world: string, a: Coordinate, b: Coordinate) {
	const x = a.x || b.x, y = a.y || b.y;
	if ((x && y) || !safeRidge(a, b)) return 0;
	const step = Math.min(Math.abs(a.x + a.y), Math.abs(b.x + b.y));
	if (step < 2 || step % 3 === 1) return 0;
	const key = [coordinateKey(a), coordinateKey(b)].sort().join('/');
	const seed = routeHash(world + '/pass/' + key);
	if (step % 3 === 0 && seed % 3 !== 0) return 0;
	for (const side of (seed % 2 ? [1, -1] : [-1, 1])) {
		const offset = (p: Coordinate) => ({ x: p.x + (y ? side : 0), y: p.y + (x ? side : 0) });
		if (!legacyWall(world, offset(a), offset(b))) return side;
	}
	return 0;
}

function turn(world: string, a: Coordinate, b: Coordinate) {
	if ((a.x && a.y) || (!a.x && !a.y)) return false;
	const side = a.x ? b.y : b.x;
	return side !== 0 && [-1, 1].some(d =>
		bypass(world, a, { x: a.x + (a.x ? d : 0), y: a.y + (a.y ? d : 0) }) === side);
}

export function closedSides(world: string, a: Coordinate, legacy = false) {
	const closed: string[] = [];
	for (const [side, dx, dy] of sides) {
		const b = { x: a.x + dx, y: a.y + dy };
		if (Math.max(Math.abs(b.x), Math.abs(b.y)) > COORDINATE_LIMIT) {
			closed.push(side);
			continue;
		}
		if (legacyWall(world, a, b)) {
			if (legacy || !(turn(world, a, b) || turn(world, b, a))) closed.push(side);
		} else if (!legacy && bypass(world, a, b)) closed.push(side);
	}
	return closed;
}

// Even metre anchors line up with the explored-map cells. Keep the whole
// settlement inside the owning Voronoi region, clear of frontier passes.
export function landmark(point: Coordinate, seed: string) {
	if (!point.x && !point.y) return { x: 400, y: 400 };
	const site = siteOffset(point);
	const choices: Coordinate[] = [];
	for (let x = -96; x <= 96; x += 16) for (let y = -96; y <= 96; y += 16) {
		if (Math.hypot(x, y) >= 56 && Math.hypot(x - site.x, y - site.y) <= 180)
			choices.push({ x: 400 + x, y: 400 + y });
	}
	return choices[routeHash(seed + '/shrine') % choices.length];
}

export function createRecipe(point: Coordinate, worldId: string, sites: Site[], level = 1, known: Recipe[] = []): Recipe {
	const id = `${worldId}:${coordinateKey(point)}`;
	const biome = sectorBiome(point, known);
	const seed = randomUUID();
	const hub = landmark(point, seed);
	const rare = random() < 0.12;
	const plan = point.x === 0 && point.y === 0 ? 0 : Math.floor(random() * 3);
	const layout = frontierLayout(plan, rare, hasTown(point, worldId, known), true, biome);
	for (const item of layout.features) {
		item.x += hub.x - 400;
		item.y += hub.y - 400;
	}
	return {
		schemaVersion: 1, id, worldId, coordinate: point,
		dimensions: { width: QUADRANT_METERS, height: QUADRANT_METERS, unit: 'meter' },
		seed, generator: 'discovery-sites-v1', contentVersion: 'frontier-v6',
		createdAt: new Date().toISOString(), difficulty: {
			level: point.x || point.y ? Math.ceil(Math.max(1, level) * 11 / 10) : 1, policy: 'discoverer-v3'
		},
		terrain: { algorithm: 'compact-kernel-v1', radius: INFLUENCE_RADIUS, biome, hueShift: sectorHue(point, known),
			sites: [...sites].sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0) },
		placements: [{ id: `${id}:landmark:0`, kind: 'landmark', ...hub, blocking: false, asset: assetReference }],
		traversal: { policy: 'mountain-passes-v3', obstacles: closedSides(worldId, point) },
		...layout
	};
}
