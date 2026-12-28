import { COORDINATE_LIMIT, MAX_DISCOVERY_LEVEL, coordinateKey, type Coordinate } from '../world.js';

export class InputError extends Error {}
export function discoveryLevel(level: number) {
	if (!Number.isInteger(level) || level < 0 || level > MAX_DISCOVERY_LEVEL) {
		throw new InputError('Discovery level must be an integer from 0 to ' + MAX_DISCOVERY_LEVEL + '.');
	}
	return level;
}
export function readLevel(headers: Headers) {
	const value = headers.get('X-WWT-Level');
	if (value === null) return 1;
	if (!/^(0|[1-9]\d{0,6})$/.test(value)) throw new InputError('Invalid discovery level.');
	return discoveryLevel(Number(value));
}
export function coordinate(value: unknown): Coordinate {
	if (!value || typeof value !== 'object' || Array.isArray(value)) throw new InputError('Expected {x, y}.');
	const obj = value as Record<string, unknown>;
	if (Object.keys(obj).some((key) => key !== 'x' && key !== 'y')) throw new InputError('Unknown coordinate field.');
	for (const axis of ['x', 'y']) {
		if (typeof obj[axis] !== 'number' || !Number.isSafeInteger(obj[axis]) || Math.abs(obj[axis]) > COORDINATE_LIMIT) {
			throw new InputError(`Coordinates must be integers within +/-${COORDINATE_LIMIT}.`);
		}
	}
	return { x: obj.x as number, y: obj.y as number };
}
export function acquisition(value: unknown): Coordinate[] {
	if (!value || typeof value !== 'object' || Array.isArray(value)) throw new InputError('Expected {coordinates: [...]}.');
	const obj = value as Record<string, unknown>;
	if (Object.keys(obj).length !== 1 || !Array.isArray(obj.coordinates)) throw new InputError('Only coordinates is accepted.');
	if (obj.coordinates.length < 1 || obj.coordinates.length > 9) throw new InputError('Request 1 to 9 missing coordinates.');
	const points = obj.coordinates.map(coordinate);
	if (new Set(points.map(coordinateKey)).size !== points.length) throw new InputError('Duplicate coordinates are not allowed.');
	return points;
}
export function queryInteger(value: string | null, fallback?: number) {
	if (value === null && fallback !== undefined) return fallback;
	if (value === null || !/^-?\d+$/.test(value)) throw new InputError('Expected an integer query parameter.');
	const number = Number(value);
	if (!Number.isSafeInteger(number) || Math.abs(number) > COORDINATE_LIMIT) throw new InputError('Query coordinate out of range.');
	return number;
}
export async function readAcquisition(request: Request) {
	if (request.headers.get('content-type')?.split(';')[0].trim() !== 'application/json') throw new InputError('Use application/json.');
	const reader = request.body?.getReader();
	if (!reader) throw new InputError('Missing JSON body.');
	const chunks: Uint8Array[] = [];
	let length = 0;
	try {
		while (true) {
			const { done, value } = await reader.read();
			if (done) break;
			length += value.length;
			// Drain excess bytes without retaining them. Cancelling Node's incoming
			// request stream can destroy its socket before the 400 response is sent.
			if (length <= 4096) chunks.push(value);
		}
	} finally { reader.releaseLock(); }
	if (length > 4096) throw new InputError('Request body exceeds 4096 bytes.');
	let body: unknown;
	try { body = JSON.parse(Buffer.concat(chunks).toString('utf8')); }
	catch { throw new InputError('Malformed JSON.'); }
	return acquisition(body);
}

export function areaQuery(params: URLSearchParams, minimum = 0) {
	const center = { x: queryInteger(params.get('x'), 0), y: queryInteger(params.get('y'), 0) };
	const radius = queryInteger(params.get('radius'), 2);
	if (radius < minimum || radius > 4) throw new InputError('Inspection radius must be ' + minimum + ' to 4.');
	return { center, radius };
}
