import { Schema, type Connection, type Model } from 'mongoose';
import type { Recipe, Site } from '../../world.js';

export type WorldIdentity = { id: string; boundaryVersion: 'discovery-sites-v1' };
type Stored<T> = { _id: string; value: T };

function immutableModel<T>(connection: Connection, name: string, collection: string): Model<Stored<T>> {
	if (connection.models[name]) return connection.models[name] as Model<Stored<T>>;
	const schema = new Schema<Stored<T>>({
		_id: { type: String, required: true, immutable: true },
		value: { type: Schema.Types.Mixed, required: true, immutable: true }
	}, { collection, versionKey: false, strict: 'throw', autoCreate: false, autoIndex: false, bufferCommands: false });
	schema.pre('save', function () {
		if (!this.isNew) throw new Error('World records are insert-only.');
	});
	const reject = () => { throw new Error('World records are insert-only.'); };
	schema.pre(['updateOne', 'updateMany', 'replaceOne', 'findOneAndUpdate', 'findOneAndReplace', 'findOneAndDelete', 'deleteOne', 'deleteMany'], reject);
	schema.pre('deleteOne', { document: true, query: false }, reject);
	schema.pre('bulkWrite', reject);
	return connection.model<Stored<T>>(name, schema);
}

export function worldModels(connection: Connection) {
	return {
		quadrants: immutableModel<Recipe>(connection, 'QuadrantRecipe', 'quadrant_recipes'),
		sites: immutableModel<Site>(connection, 'BoundarySite', 'boundary_sites'),
		world: immutableModel<WorldIdentity>(connection, 'WorldIdentity', 'world_identity')
	};
}
