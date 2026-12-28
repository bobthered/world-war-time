import wardens from '../../../content/wardens-1.json';
import { COORDINATE_LIMIT } from '../world.js';
import { InputError } from './validation.js';

// Alternate east and north legs of length 3, 4, 5, ... . Reflect the path
// inside the last addressable neighborhood. Large products need exact integers.
function destination(index: number) {
	const edge = BigInt(COORDINATE_LIMIT - 1);
	const fold = (distance: bigint) => {
		const phase = (distance + edge) % (4n * edge);
		return Number(phase <= 2n * edge ? phase - edge : 3n * edge - phase);
	};
	const east = BigInt(Math.ceil(index / 2));
	const north = BigInt(Math.floor(index / 2));
	return { x: fold(east * (east + 2n)), y: fold(north * (north + 3n)) };
}

type Stop = [string, string, string, string?, number?];
const campaigns: Stop[][] = [
	[
		['search','Lost collar','Read the orders sewn into the collar. Someone sent the Hound back to war.'],
		['supply','Muffle the bell','Wrap the clapper so it cannot call the dead back.','Lamp wick',2],
		['hunt','Second shadow','Kill the black wolf that followed the keeper out.'],
		['night','False reveille','Silence the midnight signal after dark. Rest at a lantern to change the hour.']
	],
	[
		['search','Ash register','Read the orchard register. Find the family that first raised the white flag.'],
		['supply','Bind the burns','Leave a bandage for the last witness. Make one from an herb and flax.','Bandage',1],
		['hunt','Firebreak','Kill the burrowing ember guard before it reaches the saplings.']
	],
	[
		['search','Punch clock','Read the last shift card. Its owner grew younger with every trip.'],
		['hunt','Rail patrol','Break the wolf patrol guarding the return line.'],
		['supply','Broken winch','Fit a repair kit to the rescue winch. Use iron, flax and resin.','Repair kit',1],
		['night','Night shift','Punch the missing night shift after dark. Rest at a lantern to change the hour.']
	],
	[
		['day','Measure noon','Trace the shadow while the sun is up. A lantern lets you rest until morning.'],
		['hunt','Dry river','Defeat the diving sentry at the head of the old watercourse.'],
		['supply','Thirsty crew','Bring two tonics to the stranded well diggers. Brew each with salt and berries.','Tonic',2],
		['search','Chipped dial','Recover the noon mark from the survey cache.'],
		['night','Set the dial','Reset the dial after dark when its shadow disappears. Rest at a lantern to change the hour.']
	]
];

function pilgrimage(index: number) {
	if (!index) return [];
	const from = destination(index - 1);
	const to = destination(index);
	const stops = [...campaigns[index % 4]];
	const extra: Stop[] = [
		['hunt','Intercept orders','Kill the courier beast carrying the order to resume fire.'],
		['supply','White flags','Deliver flax to replace the flags burned in the first assault.','Flax',3],
		['day','Signal the ridge','Flash the truce signal in daylight. A lantern lets you rest until dawn.'],
		['supply','Seal the breach','Patch the shelter before the guns start again.','Repair kit',2],
		['night','Count the lost','Read the names visible on the stone at night. Rest at a lantern until dusk.'],
		['hunt','Last escort','Slay the last bodyguard before it warns the warden.']
	];
	const count = Math.min(9 - stops.length, Math.max(0, index - stops.length + 2));
	stops.push(...extra.slice(0, count));
	return stops.map(([kind,label,detail,item,amount],i) => {
		const portion = (i + 1) / stops.length;
		const x = from.x + Math.round((to.x - from.x) * portion);
		const y = from.y + Math.round((to.y - from.y) * portion);
		const pattern = ['grove','cave','well','lift','hole','arch'][(index + i + 3) % 6];
		const guard = index === 1 ? 'grove' : index === 2 && i === 1 ? 'cave' : index === 3 && i === 1 ? 'well' : pattern;
		const [east,north] = index % 2 ? [0, i % 2 ? -150 : 150] : [i % 2 ? 150 : -150, 0];
		return { kind, label, detail, x, y, east, north,
			...(item ? { item, amount } : {}),
			...(kind === 'hunt' ? { guard } : {}) };
	});
}

export function bossAt(worldId: string, value: string, hours = false) {
	const tier = Number(value);
	if (!/^[1-9]\d*$/.test(value) || !Number.isSafeInteger(2 * tier + 1)) throw new InputError('Expected a positive tier.');
	const index = tier - 1;
	const cycle = Math.floor(index / wardens.length);
	const template = wardens[index % wardens.length];
	const gate = cycle % 2 && index % 4 === 0 ? 'arch' : cycle % 2 && index % 4 === 3 ? 'hole' : template.gate;
	const beyond = hours && index >= 4;
	const underways = ['Sunken Belfry','Ash Orchard','Last Lift','Hollow Dial','Frozen Cathedral','Ember Catacombs'];
	const passage = tier <= 6 ? tier-1 : (tier + Math.floor(tier/6))%6;
	const echoes = ['Siege of Glass','The Unfought War','Winter Republic','The Drowned Fleet','Empire of Dust'];
	const echo = echoes[(index - 4) % echoes.length];
	const fracture = [
		'The people shelter behind windows made of frozen seconds. Every cracked pane releases an arrow.',
		'Two armies keep surrendering to each other. Their officers disappear before they can sign the truce.',
		'In a city where spring never came, the watch is cutting firewood from its own gates.',
		'The sea has drained away. The admiral still orders a sailor overboard at every bell.',
		'A courier brought a sealed letter from a kingdom that weathered away in a single afternoon.'
	][(index - 4) % echoes.length];
	const hunt = index > 0 && template.requirement === 'hunt';
	const [east,north] = [[0,-250],[250,0],[0,250],[-250,0]][index % 4];
	return {
		...template, worldId, version: 3, tier, gate, level: 3 + index * 2,
		...(hours && tier === 4 ? { lore: 'The Architect broke the dial to spare the dead. The world cannot reach noon until you choose whose time to return.' } : {}),
		requirement: hunt ? 'fangs' : template.requirement,
		hint: hunt ? 'Carry two fangs from wolves.' : template.hint,
		id: `${worldId}:warden-v3:${tier}`, ...(beyond ? { arena: underways[passage], lore: fracture } : {}),
		name: beyond ? echo + ' · ' + tier : hours && tier === 4 ? 'The Architect' : template.name + (cycle ? ' · ' + (cycle + 1) : ''),
		entrance: { ...destination(index), feature: 'gate', ...(index ? { east, north } : {}) },
		trials: pilgrimage(index),
		hazardSeconds: Math.max(2.4, 5 - index * 0.18),
		color: ['9c5067', '427b65', '455a8e', '78558f'][index % 4]
	};
}
