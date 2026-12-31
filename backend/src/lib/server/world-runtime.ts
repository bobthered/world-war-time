import { randomUUID } from 'node:crypto';
import type { Connection } from 'mongoose';
import { checkWorld } from './contract.js';
import { MONGODB_URI, MONGODB_DB } from '$app/env/private';
import { connectDatabase } from './database.js';
import { mongoWorldStore } from './world-store.js';

export async function worldConnection() {
	const mongoose = await connectDatabase({ uri: MONGODB_URI, database: MONGODB_DB });
	return mongoose.connection;
}

// Only the development reset changes this pointer. The first world keeps
// its original identity and unprefixed recipe/site keys without migration.
function activeWorld(db: Connection) {
	return db.db!.collection<{ _id: string; id: string }>('active_world');
}

export async function worldStore(connection?: Connection) {
	const db = connection ?? await worldConnection();
	const active = await activeWorld(db).findOne({ _id: 'world' });
	if (active) checkWorld(active.id);
	return mongoWorldStore(db, active?.id);
}

export async function resetWorld(expected: string) {
	const db = await worldConnection();
	const pointer = activeWorld(db);
	const active = await pointer.findOne({ _id: 'world' });
	const current = active ? active.id : (await mongoWorldStore(db).getWorld())?.id;
	if (current !== expected) return null;
	const id = randomUUID();
	if (active) {
		const result = await pointer.updateOne({ _id: 'world', id: expected }, { $set: { id } });
		if (!result.matchedCount) return null;
	} else {
		try {
			await pointer.insertOne({ _id: 'world', id });
		} catch (error) {
			if (error && typeof error === 'object' && 'code' in error && error.code === 11000) return null;
			throw error;
		}
	}
	return { schemaVersion: 1, worldId: id, boundaryVersion: 'discovery-sites-v1' };
}
