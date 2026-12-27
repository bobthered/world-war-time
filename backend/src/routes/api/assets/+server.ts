import { json } from '@sveltejs/kit';
import { assets } from '#lib/server/assets.js';
export const GET = () => json({ schemaVersion: 1, assets: assets.manifest });
