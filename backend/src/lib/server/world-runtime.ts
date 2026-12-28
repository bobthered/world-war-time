import { MONGODB_URI, MONGODB_DB } from '$app/env/private';
import { InputError } from './validation.js';
import { connectDatabase } from './database.js';
import { mongoWorldStore } from './world-store.js';

export async function worldConnection() {
	const mongoose = await connectDatabase({ uri: MONGODB_URI, database: MONGODB_DB });
	return mongoose.connection;
}

export function brokenHours(request?: Request) {
	const name = request?.headers.get('x-wwt-world');
	if (name != null && name !== 'broken-hours' && name !== 'classic') throw new InputError('Unknown world.');
	return name === 'broken-hours';
}

export async function worldStore(request?: Request) {
	const campaign = brokenHours(request);
	return mongoWorldStore(await worldConnection(), campaign);
}
