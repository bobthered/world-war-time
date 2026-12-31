/** Public v1 contract. Coordinates are integers, +X east, +Y north. */
export type Coordinate = { x: number; y: number };
export const COORDINATE_LIMIT = 1_000_000;
export const QUADRANT_METERS = 800;
export const SITE_SPACING = 400;
export const INFLUENCE_RADIUS = 1000;
export const BIOMES = ['meadow', 'forest', 'heath', 'fen'] as const;
export type Biome = typeof BIOMES[number];
export const REGIONS = ['meadow', 'forest', 'desert', 'ice', 'marsh', 'lava', 'ruins', 'rocky'] as const;
export function habitats(value: number) {
	return REGIONS.slice(Math.floor(value), Math.ceil(value) + 1);
}

export const HABITAT_COLORS = ['#9bc956','#21654e','#e0a650','#a4e6ff','#478a91','#d14637','#a89579','#776693'];
export type RegionMix = Record<typeof REGIONS[number], number>;
export type Mix = Record<Biome, number>;
export const BIOME_COLORS: Record<Biome, string> = { meadow: '#9ab875', forest: '#326554', heath: '#b490ad', fen: '#498c99' };
export const MAX_DISCOVERY_LEVEL = 1_000_000;
export type Feature = { key: string; kind: 'cottage' | 'arch' | 'merchant' | 'relic' | 'wolf' | 'bank'; x: number; y: number };
export type Site = { id: string; x: number; y: number; biome: Biome; elevation: number };
export type AssetRef = { id: string; revision: number; sha256: string };
export type AssetManifest = AssetRef & { url: string; mediaType: string; bytes: number };
export type Recipe = {
	schemaVersion: 1;
	id: string;
	worldId: string;
	coordinate: Coordinate;
	dimensions: { width: number; height: number; unit: 'meter' };
	seed: string;
	generator: 'discovery-sites-v1';
	contentVersion: 'prototype-v1' | 'frontier-v1' | 'frontier-v2' | 'frontier-v3' | 'frontier-v4' | 'frontier-v5' | 'frontier-v6';
	features?: Feature[];
	createdAt: string;
	difficulty: { level: number; policy: 'fixed-prototype' | 'discoverer-v1' | 'discoverer-v2' | 'discoverer-v3' | 'discoverer-v4' };
	terrain: { algorithm: 'compact-kernel-v1'; radius: number; sites: Site[]; mix?: Mix; regions?: RegionMix; biome?: number; hueShift?: number };
	placements: { id: string; kind: 'landmark'; x: number; y: number; blocking: false; asset: AssetRef }[];
	traversal: { policy: 'open-ground-v1' | 'mountain-passes-v1' | 'mountain-passes-v2' | 'mountain-passes-v3'; obstacles: string[] };
	npcs: string[]; enemies: string[]; quests: string[];
	assets: AssetRef[];
};
export const coordinateKey = ({ x, y }: Coordinate) => `${x},${y}`;
export function neighborhood(center: Coordinate): Coordinate[] {
	return Array.from({ length: 9 }, (_, i) => ({ x: center.x + i % 3 - 1, y: center.y + Math.floor(i / 3) - 1 }));
}
/** Client-side planning helper: send only this result; send nothing when empty. */
export function missingNeighborhood(center: Coordinate, acquired: ReadonlySet<string>) {
	return neighborhood(center).filter((point) => !acquired.has(coordinateKey(point)));
}

/** Reference evaluator for the Godot port: independent categorical weights, not numeric biome IDs. */
export function sampleTerrain(recipe: Recipe, worldX: number, worldY: number) {
	const weights: Record<Biome, number> = { meadow: 0, forest: 0, heath: 0, fen: 0 };
	let total = 0;
	let elevation = 0;
	for (const site of recipe.terrain.sites) {
		const d2 = (worldX - site.x) ** 2 + (worldY - site.y) ** 2;
		if (d2 >= recipe.terrain.radius ** 2) continue;
		const t = 1 - d2 / recipe.terrain.radius ** 2;
		const weight = t ** 4;
		weights[site.biome] += weight;
		elevation += site.elevation * weight;
		total += weight;
	}
	if (!total) throw new Error('Terrain sample outside recipe coverage');
	for (const biome of BIOMES) weights[biome] /= total;
	if (recipe.terrain.mix) {
		// Smoothly return to the immutable shared field at every edge and corner.
		const taper = (axis: number) => {
			const t = Math.min(1, Math.abs(axis % QUADRANT_METERS) / QUADRANT_METERS);
			return 4 * t * (1 - t);
		};
		const influence = (taper(worldX) * taper(worldY)) ** 2;
		for (const biome of BIOMES) weights[biome] += influence * (recipe.terrain.mix[biome] - weights[biome]);
	}
	return { weights, elevation: elevation / total };
}


// Same projection as Godot for old worlds. Neither reader changes the stored recipe.
export function sectorValue(recipe: Recipe): number {
	const { coordinate, terrain } = recipe;
	if (terrain.biome !== undefined) return terrain.biome;
	if (!coordinate.x && !coordinate.y) return 0;
	const weights = terrain.regions;
	if (weights) return REGIONS.indexOf(REGIONS.reduce((a,b) => weights[a] >= weights[b] ? a : b));
	const mix = terrain.mix;
	if (mix) return [0, 1, 7, 4][BIOMES.indexOf(BIOMES.reduce((a,b) => mix[a] >= mix[b] ? a : b))];
	// The oldest maps have only immutable support sites. Count votes in stable order.
	const counts = { meadow: 0, forest: 0, heath: 0, fen: 0 };
	for (const site of terrain.sites) counts[site.biome]++;
	return [0, 1, 7, 4][BIOMES.indexOf(BIOMES.reduce((a,b) => counts[a] >= counts[b] ? a : b))];
}

export function sectorLabel(recipe: Recipe): string {
	const n = sectorValue(recipe);
	const percent = (n % 1) * 100;
	return habitats(n).map((family, i) =>
		family + ' ' + Number((i ? percent : 100 - percent).toFixed(2)) + '%').join(' · ');
}
