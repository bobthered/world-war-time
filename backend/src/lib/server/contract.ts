import { Ajv2020 } from 'ajv/dist/2020.js';
import schema from '../../../docs/acquire-response.schema.json';
import { coordinateKey, SITE_SPACING, type Coordinate, type Recipe, type Site } from '../world.js';
import { closedSides, landmark, frontierFeatures, frontierLayout, siteCells } from './generator.js';
import { assets, assetReference, frontierAssets } from './assets.js';
import { ensure } from './integrity.js';

const ajv = new Ajv2020().addSchema(schema, 'acquisition');
const validRecipe = ajv.getSchema<Recipe>('acquisition#/$defs/recipe')!;
const validSite = ajv.getSchema<Site>('acquisition#/$defs/site')!;
const validWorldId = ajv.compile(schema.properties.worldId);

export function checkWorld(id: unknown) {
	ensure(validWorldId(id), 'Invalid world identity.');
}

export function checkSite(site: Site, cell: Coordinate) {
	ensure(validSite(site) && site.id === coordinateKey(cell), 'Invalid support site or cell ID.');
	for (const axis of ['x', 'y'] as const) {
		const offset = site[axis] / SITE_SPACING - cell[axis];
		// Allow for floating-point cancellation near the coordinate limit.
		ensure(offset >= 0.15 - 1e-8 && offset <= 0.85 + 1e-8, 'Site outside its support cell.');
	}
}

export function checkRecipe(recipe: Recipe, worldId: string, point: Coordinate) {
	ensure(validRecipe(recipe), 'Unsupported or malformed v1 recipe at ' + (validRecipe.errors?.[0].instancePath || '/'));
	ensure(recipe.worldId === worldId && coordinateKey(recipe.coordinate) === coordinateKey(point)
		&& recipe.id === worldId + ':' + coordinateKey(point), 'World or coordinate identity mismatch.');
	ensure(Number.isFinite(Date.parse(recipe.createdAt)) && new Date(recipe.createdAt).toISOString() === recipe.createdAt,
		'Invalid discovery time.');
	ensure(recipe.placements[0].id === recipe.id + ':landmark:0', 'Unexpected landmark identity.');
	const routed = recipe.traversal.policy === 'mountain-passes-v3';
	const hub = routed ? landmark(point, recipe.seed) : { x: 400, y: 400 };
	ensure(recipe.placements[0].x === hub.x && recipe.placements[0].y === hub.y, 'Invalid shrine position.');
	const biome = recipe.terrain.biome;
	const scalar = recipe.contentVersion === 'frontier-v6';
	const hue = recipe.terrain.hueShift;
	if (hue !== undefined) {
		ensure(scalar && (!!point.x || !!point.y || hue === 0), 'Unexpected sector hue.');
	}
	const tenth = recipe.difficulty.policy === 'discoverer-v3';
	const flat = recipe.difficulty.policy === 'discoverer-v4';
	if (flat || tenth || recipe.difficulty.policy === 'discoverer-v2') {
		const level = recipe.difficulty.level;
		const valid = flat ? level >= 3 && level <= 1_000_002
			: level >= 2 && (tenth ? level <= 1_100_000 && level % 11 !== 1 : level % 3 !== 1);
		ensure(point.x || point.y ? valid : level === 1, 'Invalid discovery danger.');
		ensure(recipe.traversal.obstacles.join() === closedSides(worldId, point, recipe.traversal.policy === 'mountain-passes-v1').join(), 'Invalid mountain passes.');
	}
	const regions = scalar || recipe.contentVersion === 'frontier-v5';
	if (scalar && !point.x && !point.y) ensure(biome === 0, 'Starting meadow required.');
	const shares = recipe.terrain.regions;
	ensure(regions && !scalar ? shares && Math.abs(Object.values(shares).reduce((sum, n) => sum + n, 0) - 1) < 1e-8 :
		!shares, 'Invalid landscape shares.');
	const wild = regions || recipe.contentVersion === 'frontier-v4';
	const town = !wild || recipe.features!.some(f => f.kind === 'merchant');
	const roster = wild || recipe.contentVersion === 'frontier-v3';
	const modern = roster || recipe.contentVersion === 'frontier-v2';
	const mix = recipe.terrain.mix;
	ensure(scalar ? !mix : modern ? mix && Math.abs(Object.values(mix).reduce((sum, n) => sum + n, 0) - 1) < 1e-8 :
		!mix && recipe.difficulty.level >= 1, 'Invalid sector mix or difficulty.');
	const expectedAssets = modern ? frontierAssets(recipe.features!.some((f) => f.kind === 'relic'), roster, wild, town, regions, biome) : [assetReference];
	ensure(recipe.assets.length === expectedAssets.length && expectedAssets.every(({ id, revision, sha256 }, i) =>
		recipe.assets[i].id === id && recipe.assets[i].revision === revision && recipe.assets[i].sha256 === sha256),
		'Incompatible sector content.');
	if (recipe.contentVersion !== 'prototype-v1') {
		const actual = recipe.features!;
		const rare = actual.some((item) => item.kind === 'relic');
		if (wild) {
			const refs = frontierLayout(0, rare, town, regions, biome);
			ensure(town || point.x !== 0 || point.y !== 0, 'Missing starting settlement.');
			for (const key of ['enemies', 'npcs', 'quests'] as const) {
				ensure(JSON.stringify(recipe[key]) === JSON.stringify(refs[key]), 'Unexpected wilderness content.');
			}
		}
		ensure([0, 1, 2].some((plan) => {
			const expanded = routed || recipe.traversal.policy === 'mountain-passes-v2';
			const expected = wild ? frontierLayout(plan, rare, town, regions, biome, expanded).features : frontierFeatures(plan, rare, modern);
			return expected.length === actual.length && expected.every(({ key, kind, x, y }, i) =>
				key === actual[i].key && kind === actual[i].kind && x + hub.x - 400 === actual[i].x && y + hub.y - 400 === actual[i].y);
		}), 'Unsupported settlement or obstructed route.');
	} else {
		ensure(recipe.terrain.sites.every((s) => s.biome !== 'fen'), 'Unknown legacy biome.');
	}
	assets.required([recipe]);
	const cells = new Map(siteCells(point).map((cell) => [coordinateKey(cell), cell]));
	let previous = '';
	for (const site of recipe.terrain.sites) {
		const cell = cells.get(site.id);
		ensure(cell && site.id > previous, 'Missing, duplicate or unordered support cells.');
		checkSite(site, cell);
		previous = site.id;
	}
}

export function checkCanonical(recipe: Recipe, canonical: Map<string, Site>) {
	for (const site of recipe.terrain.sites) checkCanonicalSite(site, canonical);
}

export function checkCanonicalSite(site: Site, canonical: Map<string, Site>) {
	const stored = canonical.get(site.id);
	ensure(stored && stored.x === site.x && stored.y === site.y && stored.biome === site.biome
		&& stored.elevation === site.elevation, 'Missing or conflicting support site ' + site.id + '.');
}
