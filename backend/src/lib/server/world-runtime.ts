import { MONGODB_URI, MONGODB_DB } from '$app/env/private';
import { connectDatabase } from './database.js';
import { mongoWorldStore } from './world-store.js';

export async function worldConnection() {
	const mongoose = await connectDatabase({ uri: MONGODB_URI, database: MONGODB_DB });
	return mongoose.connection;
}

export async function worldStore() {
	return mongoWorldStore(await worldConnection());
}
