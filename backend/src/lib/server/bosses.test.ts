import { describe, expect, it } from 'vitest';
import { COORDINATE_LIMIT } from '../world.js';
import { bossAt } from './bosses.js';

describe('warden route', () => {
	it('leaves wilderness between later gates and keeps the original first three destinations', () => {
		const sites = new Set<string>();
		let previous = bossAt('world', '1').entrance;
		expect(previous).toEqual({ x: 0, y: 0, feature: 'gate' });
		for (let i = 1; i <= 121; i++) {
			const { entrance, level, id } = bossAt('world', String(i));
			expect(level).toBe(2 * i + 1);
			expect(id).toBe('world:warden-v2:' + i);
			const walk = Math.abs(entrance.x - previous.x) + Math.abs(entrance.y - previous.y);
			expect(walk).toBe(i === 1 ? 0 : i < 4 ? 1 : 3);
			sites.add(entrance.x + ',' + entrance.y);
			previous = entrance;
		}
		expect(sites.size).toBe(121);
		expect(bossAt('world', '3').entrance).toMatchObject({ x: 1, y: 1 });
		expect(bossAt('world', '5')).toMatchObject({ gate: 'arch', requirement: 'fangs' });
		expect(bossAt('world', '8').gate).toBe('hole');
	});
	it('keeps the full neighborhood addressable even at the turnaround', () => {
		const last = (2 * COORDINATE_LIMIT - 1) ** 2;
		const at = (tier: number) => bossAt('world', String(tier)).entrance;
		for (const i of [Math.floor(last / 3), Math.ceil(last / 3) + 2, last, 2 * last - 1, 4_000_000_000_000_000]) {
			expect(Math.max(Math.abs(at(i).x), Math.abs(at(i).y))).toBeLessThan(COORDINATE_LIMIT);
		}
	});
	it('keeps distinct encounter identities when templates repeat and rejects invalid tiers', () => {
		const first = bossAt('world', '1');
		expect(bossAt('world', '5').name).toContain(first.name);
		expect(bossAt('other', '1').id).not.toBe(first.id);
		for (const tier of ['0', '2.5', '01', '-4', '1e3', '9007199254740991']) {
			expect(() => bossAt('world', tier)).toThrow();
		}
	});
});
