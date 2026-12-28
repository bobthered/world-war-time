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
	readonly campaign?: boolean;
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

function checkKey(row: { _id: string; value: Recipe }) {
	const point = row.value?.coordinate;
	ensure(point && Number.isSafeInteger(point.x) && Number.isSafeInteger(point.y)
		&& coordinateKey(point) === row._id, 'Invalid recipe storage key ' + row._id);
	return row.value;
}

export function mongoWorldStore(connection: Connection, campaign = false): WorldStore {
	const models = worldModels(connection, campaign);
	return {
		campaign,
		async totals() {
			const [sites, [summary]] = await Promise.all([
				models.sites.countDocuments(),
				models.quadrants.aggregate<Omit<Totals, 'sites' | 'areaKm2'>>([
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
			const row = await models.quadrants.findById(coordinateKey(point)).lean().exec();
			if (!row) return null;
			return checkKey(row as { _id: string; value: Recipe });
		},
		async listRecipes(points) {
			const rows = await models.quadrants.find({ _id: { $in: points.map(coordinateKey) } }).lean().exec();
			return rows.map((row) => checkKey(row as { _id: string; value: Recipe })).sort((a, b) => a.coordinate.y - b.coordinate.y || a.coordinate.x - b.coordinate.x);
		},
		insertRecipe: (recipe) => insertOnce<Recipe>(models.quadrants, coordinateKey(recipe.coordinate), recipe),
		async getSites(ids) {
			return (await models.sites.find({ _id: { $in: ids } }).lean().exec()).map((row) => {
				ensure(row.value?.id === row._id, 'Invalid support storage key ' + row._id);
				return row.value as Site;
			});
		},
		insertSite: (site) => insertOnce(models.sites, site.id, site),
		async getWorld() {
			const row = await models.world.findById('world').lean().exec();
			if (!row) return null;
			checkWorld(row.value?.id);
			return row.value as WorldIdentity;
		},
		insertWorld: (world) => insertOnce(models.world, 'world', world)
	};
}
