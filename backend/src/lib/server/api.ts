import { IntegrityError } from './integrity.js';
import { json } from '@sveltejs/kit';
import { InputError } from './validation.js';

export function apiError(error: unknown) {
	if (error instanceof IntegrityError) {
		return json({ error: { code: 'WORLD_INTEGRITY', message: 'Stored world data is inconsistent or unsupported. Check the atlas diagnostics.' } }, { status: 409 });
	}
	if (error instanceof InputError) return json({ error: { code: 'INVALID_REQUEST', message: error.message } }, { status: 400 });
	// Never serialize driver errors, connection strings, or stack traces to clients.
	return json({ error: { code: 'WORLD_UNAVAILABLE', message: 'World storage unavailable. Retry the same coordinates; existing recipes are retained.' } }, { status: 503 });
}
