import wardens from '../../../content/wardens-1.json';
import { COORDINATE_LIMIT } from '../world.js';
import { InputError } from './validation.js';

// Keep the opening journey, then skip two sites between later encounters.
// Reverse at the edge of the address space so later tiers remain reachable.
function entrance(index: number) {
	const last = (2 * COORDINATE_LIMIT - 1) ** 2 - 1;
	const distance = index <= 2 ? index : 2 + ((index - 2) % (2 * last)) * 3;
	const step = last - Math.abs(distance % (2 * last) - last);
	const radius = Math.floor((Math.sqrt(step) + 1) / 2);
	if (!radius) return { x: 0, y: 0 };
	const side = 2 * radius;
	const offset = step - (side - 1) ** 2;
	const pos = offset % side + 1 - radius;
	switch (Math.floor(offset / side)) {
		case 0: return { x: radius, y: pos };
		case 1: return { x: -pos, y: radius };
		case 2: return { x: -radius, y: -pos };
		default: return { x: pos, y: -radius };
	}
}

export function bossAt(worldId: string, value: string) {
	const tier = Number(value);
	if (!/^[1-9]\d*$/.test(value) || !Number.isSafeInteger(2 * tier + 1)) throw new InputError('Expected a positive tier.');
	const index = tier - 1;
	const cycle = Math.floor(index / wardens.length);
	const template = wardens[index % wardens.length];
	const gate = cycle % 2 && index % 4 === 0 ? 'arch' : cycle % 2 && index % 4 === 3 ? 'hole' : template.gate;
	const hunt = index > 0 && template.requirement === 'hunt';
	return {
		...template, worldId, version: 2, tier, gate, level: 3 + index * 2,
		requirement: hunt ? 'fangs' : template.requirement,
		hint: hunt ? 'Carry two fangs from wolves or Thornharts.' : template.hint,
		id: `${worldId}:warden-v2:${tier}`, name: template.name + (cycle ? ' · ' + (cycle + 1) : ''),
		entrance: { ...entrance(index), feature: 'gate' },
		hazardSeconds: Math.max(2.4, 5 - index * 0.18),
		color: ['9c5067', '427b65', '455a8e', '78558f'][index % 4]
	};
}
