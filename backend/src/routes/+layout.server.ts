import { MONGODB_DB, MONGODB_URI } from '$app/env/private';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = () => ({
	demo: process.env.WWT_DEMO === '1' && MONGODB_DB === 'wwt_temporary_demo'
		&& MONGODB_URI.startsWith('mongodb://127.0.0.1:')
});
