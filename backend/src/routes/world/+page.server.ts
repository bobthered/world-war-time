import { error } from '@sveltejs/kit';
import { worldStore } from '#lib/server/world-runtime.js';
import { inspect } from '#lib/server/diagnostics.js';
import { IntegrityError } from '#lib/server/integrity.js';
import { areaQuery, InputError } from '#lib/server/validation.js';
import { COORDINATE_LIMIT, coordinateKey, missingNeighborhood } from '#lib/world.js';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ url, setHeaders }) => {
	setHeaders({ 'cache-control': 'no-store' });
	let area;
	try { area = areaQuery(url.searchParams, 1); }
	catch (err) { error(400, err instanceof InputError ? err.message : 'Invalid coordinates'); }
	const { center, radius } = area;
	const layer = url.searchParams.get('layer') === 'elevation' ? 'elevation' : 'biomes';
	const view = { center, radius, layer };
	try {
		const store = await worldStore();
		const [{ recipes, report }, totals] = await Promise.all([inspect(store, center, radius), store.totals()]);
		if (!report.worldId && (totals.sites || totals.recipes)) throw new IntegrityError('Missing world identity');
		const missing = missingNeighborhood(center, new Set(recipes.map((r) => coordinateKey(r.coordinate))))
			.filter((p) => Math.abs(p.x) <= COORDINATE_LIMIT && Math.abs(p.y) <= COORDINATE_LIMIT);
		return { ...view, recipes, report, totals, missing: report.issues.length ? [] : missing, problem: '' };
	} catch (err) {
		const problem = err instanceof IntegrityError
			? 'Inconsistent storage keys or world identity. Check the Atlas records before discovery.'
			: 'World storage unavailable. Check the Atlas connection and retry.';
		return { ...view, recipes: [], report: null, totals: null, missing: [], problem };
	}
};
