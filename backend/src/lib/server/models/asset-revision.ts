import { createHash } from 'node:crypto';
import { Schema, type Connection } from 'mongoose';
import { assets } from '../assets.js';
import { ensure } from '../integrity.js';
import type { AssetManifest } from '../../world.js';

const schema = new Schema({
	_id: String,
	sha256: { type: String, immutable: true, required: true },
	mediaType: { type: String, immutable: true, required: true },
	payload: { type: Buffer, immutable: true, required: true }
}, { versionKey: false, autoCreate: false, strict: 'throw' });

function revisions(db: Connection) {
	return db.models.AssetRevision ?? db.model('AssetRevision', schema, 'asset_revisions');
}

// Only an explicit acquisition publishes files. Reads never create or replace data.
export async function publishAssets(db: Connection, manifests: AssetManifest[]) {
	const model = revisions(db);
	await Promise.all(manifests.map(async (m) => {
		const _id = m.id + '/' + m.revision;
		const source = assets.lookup(m.id, String(m.revision));
		ensure(source && source.manifest.sha256 === m.sha256, 'Unregistered asset.');
		if (!(await model.exists({ _id, sha256: m.sha256 }))) {
			try {
				await model.create({ _id, sha256: m.sha256, mediaType: m.mediaType, payload: source.bytes });
			} catch (err) {
				if (!(err && typeof err === 'object' && 'code' in err && err.code === 11000)) throw err;
				ensure(await model.exists({ _id, sha256: m.sha256 }), 'Conflicting asset revision.');
			}
		}
	}));
}

export async function readAsset(db: Connection, m: AssetManifest): Promise<Buffer | null> {
	const row = await revisions(db).findById(m.id + '/' + m.revision).exec();
	if (!row) return null;
	const bytes: Buffer = row.get('payload');
	ensure(row.get('mediaType') === m.mediaType && row.get('sha256') === m.sha256 &&
		bytes.length === m.bytes && createHash('sha256').update(bytes).digest('hex') === m.sha256,
		'Stored asset differs from approved revision.');
	return bytes;
}
