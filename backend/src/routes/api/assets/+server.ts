import { json } from '@sveltejs/kit';
import { markerAsset } from '#lib/server/assets.js';
export const GET = () => json({ schemaVersion: 1, assets: [markerAsset] });
