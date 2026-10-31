import type { Connection, Model } from 'mongoose';
import { coordinateKey, type Coordinate, type Recipe, type Site } from '../world.js';
import { worldModels, type WorldIdentity } from './models/world.js';

export interface WorldStore {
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

export function mongoWorldStore(connection: Connection): WorldStore {
	const models = worldModels(connection);
	return {
		async getRecipe(point) {
			return (await models.quadrants.findById(coordinateKey(point)).lean().exec())?.value as Recipe ?? null;
		},
		async listRecipes(points) {
			const rows = await models.quadrants.find({ _id: { $in: points.map(coordinateKey) } }).lean().exec();
			return rows.map((row) => row.value as Recipe).sort((a, b) => a.coordinate.y - b.coordinate.y || a.coordinate.x - b.coordinate.x);
		},
		insertRecipe: (recipe) => insertOnce<Recipe>(models.quadrants, coordinateKey(recipe.coordinate), recipe),
		async getSites(ids) {
			return (await models.sites.find({ _id: { $in: ids } }).lean().exec()).map((row) => row.value as Site);
		},
		insertSite: (site) => insertOnce(models.sites, site.id, site),
		async getWorld() { return (await models.world.findById('world').lean().exec())?.value as WorldIdentity ?? null; },
		insertWorld: (world) => insertOnce(models.world, 'world', world)
	};
}
