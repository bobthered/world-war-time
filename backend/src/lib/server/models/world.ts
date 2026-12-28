import { Schema, type Connection, type Model } from 'mongoose';
import { BIOMES, coordinateKey, type AssetRef, type Feature, type Recipe, type Site } from '../../world.js';
import { checkRecipe, checkSite, checkWorld } from '../contract.js';
import { ensure } from '../integrity.js';

export type WorldIdentity = { id: string; boundaryVersion: 'discovery-sites-v1' };
type Stored<T> = { _id: string; value: T };

// Preserve the v1 JSON shape. Nested records have their own stable IDs.
const nested = { _id: false, strict: 'throw', versionKey: false } as const;
const text = { type: String, required: true, cast: false } as const;
const number = { type: Number, required: true, cast: false } as const;
const list = { required: true, default: undefined, castNonArrays: false } as const;
const asset = new Schema<AssetRef>({ id: text, revision: number, sha256: text }, nested);
const site = new Schema<Site>({
	id: text, x: number, y: number, biome: { ...text, enum: [...BIOMES] }, elevation: number
}, nested);
const identity = new Schema<WorldIdentity>({
	id: text, boundaryVersion: { ...text, enum: ['discovery-sites-v1'] }
}, nested);
const placement = new Schema<Recipe['placements'][number]>({
	id: text, kind: text, x: number, y: number, blocking: { type: Boolean, required: true, cast: false },
	asset: { type: asset, required: true }
}, nested);
const reserved = { ...list, type: [String], validate: (items: unknown[]) => items.length === 0 };
const feature = new Schema<Feature>({ key: text, kind: text, x: number, y: number }, nested);
const references = { ...list, type: [String] };
const recipe = new Schema<Recipe>({
	schemaVersion: number, id: text, worldId: text, coordinate: { x: number, y: number },
	dimensions: { width: number, height: number, unit: text },
	seed: text, generator: text, contentVersion: text, createdAt: text,
	difficulty: { level: number, policy: text },
	terrain: { algorithm: text, radius: number, sites: { ...list, type: [site] },
		biome: { type: Number, cast: false },
		regions: { type: new Schema({ meadow: number, forest: number, desert: number, ice: number, marsh: number, lava: number, ruins: number, rocky: number }, nested), default: undefined },
		mix: { type: new Schema({ meadow: number, forest: number, heath: number, fen: number }, nested), default: undefined } },
	placements: { ...list, type: [placement] },
	traversal: { policy: text, obstacles: reserved },
	features: { type: [feature], default: undefined, castNonArrays: false },
	npcs: references, enemies: references, quests: references, assets: { ...list, type: [asset] }
}, nested);

const options = { versionKey: false, strict: 'throw', autoCreate: false, autoIndex: false, bufferCommands: false } as const;
const keyField = { ...text, immutable: true } as const;
const valueField = { required: true, immutable: true } as const;
const records = {
	recipe: new Schema<Stored<Recipe>>({ _id: keyField, value: { type: recipe, ...valueField } }, options),
	site: new Schema<Stored<Site>>({ _id: keyField, value: { type: site, ...valueField } }, options),
	identity: new Schema<Stored<WorldIdentity>>({ _id: keyField, value: { type: identity, ...valueField } }, options)
};

function immutableModel<T>(connection: Connection, name: string, collection: string,
	template: Schema<Stored<T>>, validate: (id: string, value: T) => void): Model<Stored<T>> {
	if (connection.models[name]) return connection.models[name] as Model<Stored<T>>;
	const schema = template.clone();
	schema.pre('validate', function () {
		const row: Stored<T> = this.toObject();
		if (this.isNew && row.value) validate(row._id, row.value);
	});
	schema.pre('save', function () {
		if (!this.isNew) throw new Error('World records are insert-only.');
	});
	const reject = () => { throw new Error('World records are insert-only.'); };
	schema.pre(['updateOne', 'updateMany', 'replaceOne', 'findOneAndUpdate', 'findOneAndReplace', 'findOneAndDelete', 'deleteOne', 'deleteMany'], reject);
	schema.pre('deleteOne', { document: true, query: false }, reject);
	schema.pre('bulkWrite', reject);
	return connection.model<Stored<T>>(name, schema, collection);
}

export function worldModels(connection: Connection, campaign = false) {
	const prefix = campaign ? 'hours_' : '';
	return {
		quadrants: immutableModel<Recipe>(connection, prefix + 'QuadrantRecipe', prefix + 'quadrant_recipes', records.recipe, (key, value) => {
			checkRecipe(value, value.worldId, value.coordinate);
			ensure(key === coordinateKey(value.coordinate), 'Invalid recipe key.');
		}),
		sites: immutableModel<Site>(connection, prefix + 'BoundarySite', prefix + 'boundary_sites', records.site, (key, value) => {
			const [x, y] = key.split(',').map(Number);
			ensure(Number.isSafeInteger(x) && Number.isSafeInteger(y) && value.id === key, 'Invalid site key.');
			checkSite(value, { x, y });
		}),
		world: immutableModel<WorldIdentity>(connection, prefix + 'WorldIdentity', prefix + 'world_identity', records.identity, (key, value) => {
			ensure(key === 'world', 'Invalid world key.');
			checkWorld(value.id);
		})
	};
}
