import type { Connection, Model } from 'mongoose';
import { checkWorld } from './contract.js';
import { ensure } from './integrity.js';
import { coordinateKey, QUADRANT_METERS, type Coordinate, type Recipe, type Site } from '../world.js';
import { worldModels, type WorldIdentity } from './models/world.js';

export type Totals = {
	recipes: number; sites: number; areaKm2: number; placements: number;
	minX: number | null; maxX: number | null; minY: number | null; maxY: number | null;
	first: string | null; latest: string | null;
};
export interface WorldStore {
	totals(): Promise<Totals>;
	getRecipe(point: Coordinate): Promise<Recipe | null>;
	listRecipes(points: Coordinate[]): Promise<Recipe[]>;
	insertRecipe(recipe: Recipe): Promise<Recipe>;
	getSites(ids: string[]): Promise<Site[]>;
	insertSite(site: Site): Promise<Site>;
	getWorld(): Promise<WorldIdentity | null>;
	insertWorld(world: WorldIdentity): Promise<WorldIdentity>;
}

/** Mongo's unique _id arbitrates simultaneous discoveries. Never update or replace. */
async function insertOnce<T>(model: Model<{ _id: string; value: T }>, id: string, value: T): Promise<T> {
	try {
		await model.create({ _id: id, value });
		return value;
	} catch (error) {
		if (!(error && typeof error === 'object' && 'code' in error && error.code === 11000)) throw error;
		const existing = await model.findById(id).lean().exec();
		if (!existing) throw new Error('Concurrent insert did not yield a stored record. Retry acquisition.');
		return existing.value as T;
	}
}

function checkKey(row: { _id: string; value: Recipe }, prefix: string) {
	const point = row.value?.coordinate;
	ensure(point && Number.isSafeInteger(point.x) && Number.isSafeInteger(point.y)
		&& prefix + coordinateKey(point) === row._id, 'Invalid recipe storage key ' + row._id);
	return row.value;
}

export function mongoWorldStore(connection: Connection, generation?: string): WorldStore {
	// Legacy coordinates have no prefix. Pin one world for the full request,
	// including writes that finish after another client starts a fresh map.
	if (generation !== undefined) checkWorld(generation);
	const prefix = generation ? generation + ':' : '';
	const scope = { _id: generation ? new RegExp('^' + prefix) : /^[^:]+$/ };
	const key = (point: Coordinate) => prefix + coordinateKey(point);
	const models = worldModels(connection);
	return {
		async totals() {
			const [sites, [summary]] = await Promise.all([
				models.sites.countDocuments(scope),
				models.quadrants.aggregate<Omit<Totals, 'sites' | 'areaKm2'>>([
					{ $match: scope },
					{ $group: {
						_id: null, recipes: { $sum: 1 },
						placements: { $sum: { $cond: [{ $isArray: '$value.placements' }, { $size: '$value.placements' }, 0] } },
						minX: { $min: '$value.coordinate.x' }, maxX: { $max: '$value.coordinate.x' },
						minY: { $min: '$value.coordinate.y' }, maxY: { $max: '$value.coordinate.y' },
						first: { $min: '$value.createdAt' }, latest: { $max: '$value.createdAt' }
					} },
					{ $project: { _id: 0 } }
				])
			]);
			const counts = summary ?? { recipes: 0, placements: 0, minX: null, maxX: null, minY: null, maxY: null, first: null, latest: null };
			return { ...counts, sites, areaKm2: counts.recipes * QUADRANT_METERS ** 2 / 1e6 };
		},
		async getRecipe(point) {
			const row = await models.quadrants.findById(key(point)).lean().exec();
			if (!row) return null;
			return checkKey(row as { _id: string; value: Recipe }, prefix);
		},
		async listRecipes(points) {
			const rows = await models.quadrants.find({ _id: { $in: points.map(key) } }).lean().exec();
			return rows.map((row) => checkKey(row as { _id: string; value: Recipe }, prefix)).sort((a, b) => a.coordinate.y - b.coordinate.y || a.coordinate.x - b.coordinate.x);
		},
		insertRecipe: (recipe) => insertOnce<Recipe>(models.quadrants, key(recipe.coordinate), recipe),
		async getSites(ids) {
			return (await models.sites.find({ _id: { $in: ids.map((id) => prefix + id) } }).lean().exec()).map((row) => {
				ensure(row.value && prefix + row.value.id === row._id, 'Invalid support storage key ' + row._id);
				return row.value as Site;
			});
		},
		insertSite: (site) => insertOnce(models.sites, prefix + site.id, site),
		async getWorld() {
			if (generation) return { id: generation, boundaryVersion: 'discovery-sites-v1' };
			const row = await models.world.findById('world').lean().exec();
			if (!row) return null;
			checkWorld(row.value?.id);
			return row.value as WorldIdentity;
		},
		insertWorld(world) {
			ensure(!generation, 'This world already has an identity.');
			return insertOnce(models.world, 'world', world);
		}
	};
}
