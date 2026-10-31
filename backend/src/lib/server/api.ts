import { json } from '@sveltejs/kit';
import { InputError } from './validation.js';

export function apiError(error: unknown) {
	if (error instanceof InputError) return json({ error: { code: 'INVALID_REQUEST', message: error.message } }, { status: 400 });
	// Never serialize driver errors, connection strings, or stack traces to clients.
	return json({ error: { code: 'WORLD_UNAVAILABLE', message: 'World storage unavailable. Retry the same coordinates; existing recipes are retained.' } }, { status: 503 });
}
