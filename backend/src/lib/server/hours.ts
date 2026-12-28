import { sectorValue, type Coordinate, type Feature, type Recipe } from '../world.js';

// Broad folded climate bands provide a direction of travel even after a long
// sequence of neighbor averages. Local variance remains signed and bounded.
export function climate({ x, y }: Coordinate, known: Recipe[], rng: () => number) {
	if (!x && !y) return 0;
	const distance = Math.hypot(x, y) + .38 * Math.sin(.8*y) + .31 * Math.sin(.6*x);
	const target = 7 - Math.abs(7 - (1.22 * distance) % 14);
	const mean = known.length ? known.reduce((sum, r) => sum + sectorValue(r), 0) / known.length : target;
	const value = Math.max(0, Math.min(7, mean + .78*(target - mean) + .74*(rng() - .5)));
	return Math.abs(Math.round(value)-value) < .2 ? Math.round(value) : Math.round(value*10000)/10000;
}

const lots = [[-15,10],[-24,10],[-15,20],[-24,20],[-33,10],[-33,20],[-7,16],[-7,26],[-24,30],[-34,30]];
export const plans = {
	farm: [0,2,6], fishery: [6,7], mine: [4,1,0,6], fort: [0,1,4,5,9,8,2],
	market: [0,1,4,5,9,8,7,6,2], abbey: [3,5,8,1,2], refuge: [0,1,2,3,4,5],
	outlaws: [4,3,8], ghost: [0,5,7,8], college: [0,1,4,5,3,2]
};
const themes = Object.keys(plans) as (keyof typeof plans)[];
export const incidents = ['camp', 'caravan', 'battlefield', 'grave', 'observatory', 'wreck', 'shrine', 'vault'];
// Same 100-million ticket curve as market.gd. Preserve both endpoints.
function table(n: number) {
	let lo = 0, hi = 8;
	let weights: number[] = [];
	for (let i = 0; i < 42; i++) {
		const shape = (lo + hi) / 2;
		weights = Array.from({ length:n }, (_, j) => 50_000_000 * Math.pow(.0002, Math.pow(j/(n-1), shape)));
		if (weights.reduce((a,b) => a+b) > 100_000_000) hi = shape;
		else lo = shape;
	}
	let total = 0;
	return weights.map(w => Math.round(total += w));
}
export const thresholds = table(incidents.length);

// Stable lots are outside the through roads and the stage and gate anchors.
export function hoursFeatures(point: Coordinate, seed: string, rare: boolean, town: boolean, biome: number) {
	const home = point.x === 0 && point.y === 0;
	const hex = seed.replaceAll('-', '');
	const result: Feature[] = [];
	function place(key: string, kind: Feature['kind'], x: number, y: number) {
		result.push({ key, kind, x:400+x, y:400+y });
	}
	if (town) {
		const theme = home ? 'farm' : themes[parseInt(hex.slice(0,4),16)%themes.length];
		place(theme,'district',-14,30);
		for (const i of plans[theme]) place('house-'+i,'cottage',...lots[i] as [number,number]);
		place('mira','merchant',-5,0);
		place('fang','wolf',-28,-6);
		if (home || ['market','fort','college'].includes(theme)) place('bank','bank',6,-3);
	}
	if (rare) place('sunstone','relic',11,25);
	const spots = [[-48,8],[8,48],[-8,-48],[48,-8],[-110,8],[8,-110],[110,8],[-8,110],
		[-218,8],[8,218],[218,-8],[-8,-218],[-311,-8],[-8,311],[311,8],[8,-311]];
	const outskirts = ['herd','hunters','oasis','lost','ferry','kiln','library','quarry'];
	const intro = ['caravan','battlefield','grave','camp','wreck','shrine','observatory','camp'];
	for (const [i,[x,y]] of spots.entries()) {
		// Stream the UUID through a small stable mixer to avoid fixed UUID bits.
		let h = i + 1;
		for (const c of hex) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
		const ticket = Math.floor((h >>> 0)/4294967296*100_000_000);
		const event = incidents[thresholds.findIndex(t => t > ticket)];
		const family = Math.round(biome);
		const key = home && i < intro.length ? intro[i] : i === 1 ? 'habitat' + family :
			i >= 8 && event === 'camp' ? outskirts[family] : event;
		place(key+'-'+i,'discovery',x,y);
	}
	return result;
}
