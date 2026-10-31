import { MONGODB_URI, MONGODB_DB } from '$app/env/private';
import { connectDatabase } from './database.js';
import { mongoWorldStore } from './world-store.js';

export async function worldStore() {
	const mongoose = await connectDatabase({ uri: MONGODB_URI, database: MONGODB_DB });
	return mongoWorldStore(mongoose.connection);
}
