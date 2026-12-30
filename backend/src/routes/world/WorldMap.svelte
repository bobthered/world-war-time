<script lang="ts">
	import { A, Canvas, Div, Span } from 'sveltewind/components';
	import { HABITAT_COLORS, sectorValue, sectorLabel, COORDINATE_LIMIT, coordinateKey, QUADRANT_METERS, sampleTerrain, type Coordinate, type Recipe } from '#lib/world.js';
	import { Diamond, TriangleAlert } from '@lucide/svelte';

	let { center, radius, layer, recipes, flagged, overlay, move }: {
		center: Coordinate; radius: number; layer: string; recipes: Recipe[];
		flagged: Set<string>; overlay: boolean; move: (dx: number, dy: number) => void;
	} = $props();
	let canvas = $state<HTMLCanvasElement | null>(null);
	const side = $derived(radius * 2 + 1);
	const resolution = $derived(Math.floor(450 / side));
	const width = $derived(side * resolution);
	const tiles = $derived.by(() => {
		const byId = new Map(recipes.map((r) => [coordinateKey(r.coordinate), r]));
		return Array.from({ length: side ** 2 }, (_, i) => {
			const col = i % side, row = Math.floor(i / side);
			const point = { x: center.x + col - radius, y: center.y + radius - row };
			const key = coordinateKey(point);
			const outside = Math.max(Math.abs(point.x), Math.abs(point.y)) > COORDINATE_LIMIT;
			return { col, row, point, key, outside, recipe: byId.get(key) };
		});
	});

	const colors = HABITAT_COLORS.map(hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16)));
	$effect(() => {
		const ctx = canvas?.getContext('2d');
		if (!ctx) return;
		const image = ctx.createImageData(width, width);
		const n = resolution;
		for (const { recipe, point, col, row } of tiles) {
			if (!recipe) continue;
			const value = sectorValue(recipe);
			for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
				const wx = (point.x + (x + 0.5) / n) * QUADRANT_METERS;
				const wy = (point.y + 1 - (y + 0.5) / n) * QUADRANT_METERS;
				const elevation = layer === 'elevation' ? sampleTerrain(recipe, wx, wy).elevation : 0;
				// Show area fractions per storage address. The game uses the actual Voronoi hull.
				const family = (x + .5) / n < 1 - (value % 1) ? Math.floor(value) : Math.ceil(value);
				const i = 4 * ((row * n + y) * width + col * n + x);
				const t = elevation / 8;
				for (let k = 0; k < 3; k++) {
					image.data[i + k] = layer === 'elevation'
						? [31, 66, 91][k] * (1 - t) + [255, 222, 139][k] * t
						: colors[family][k];
				}
				image.data[i + 3] = 255;
			}
		}
		ctx.putImageData(image, 0, 0);
	});

	let start: { x: number; y: number; id: number } | undefined;
	let dragged = false;
	function release(event: PointerEvent & { currentTarget: HTMLDivElement }) {
		if (!start || event.pointerId !== start.id) return;
		const step = event.currentTarget.clientWidth / side;
		const dx = start.x - event.clientX, dy = event.clientY - start.y;
		start = undefined;
		dragged = Math.hypot(dx, dy) > 8;
		if (dragged) move(Math.round(dx / step), Math.round(dy / step));
	}
</script>

<Div class="atlas-surface relative aspect-square touch-none select-none overflow-hidden"
	onpointerdown={(event) => {
		if (event.isPrimary && event.button === 0) {
			dragged = false;
			start = { x: event.clientX, y: event.clientY, id: event.pointerId };
		}
	}}
	onpointermove={(event) => {
		if (start && start.id === event.pointerId && Math.hypot(event.clientX - start.x, event.clientY - start.y) > 8)
			event.currentTarget.setPointerCapture(event.pointerId);
	}}
	onpointerup={release} onpointercancel={() => start = undefined}
	ondragstart={(event) => event.preventDefault()}>
	<Canvas bind:element={canvas} {width} height={width} aria-hidden="true" class="absolute inset-0 size-full" />
	<Div class="absolute inset-0 grid" style={'grid-template-columns:repeat(' + side + ',minmax(0,1fr))'}>
		{#each tiles as tile (tile.key)}
			<Div class={['relative min-w-0', overlay ? 'ring-1 ring-inset ring-stone-600/10' : '',
				tile.outside ? 'bg-stone-300' : '', flagged.has(tile.key) ? 'ring-2 ring-inset ring-red-700' : ''].join(' ')}>
				{#if tile.recipe}
					<A href={'/world/' + tile.point.x + '/' + tile.point.y + '?radius=' + radius + '&layer=' + layer}
						class="absolute inset-0 block p-0 hover:bg-white/15 focus-visible:ring-2 focus-visible:ring-white"
						aria-label={'Inspect quadrant ' + tile.point.x + ', ' + tile.point.y}
						title={tile.key + ' · ' + sectorLabel(tile.recipe) + ' · Hue ' + (tile.recipe.terrain.hueShift ?? 0) + '° · Level ' + tile.recipe.difficulty.level + ' · ' + tile.recipe.createdAt.slice(0, 10)}
						onclick={(event) => { if (dragged && event.detail) event.preventDefault(); }}>
						{#if overlay}
							{#each tile.recipe.placements as item}
								<Span class="absolute -translate-x-1/2 -translate-y-1/2 text-stone-800"
									style={'left:' + 100 * item.x / QUADRANT_METERS + '%;top:' + 100 * (1 - item.y / QUADRANT_METERS) + '%'}>
									<Diamond size={14} fill="#f8cc77" />
								</Span>
							{/each}
							<Span class="map-label absolute bottom-1 left-1 rounded bg-white/85 px-1 font-mono text-stone-900">{tile.key}</Span>
						{/if}
					</A>
				{:else if overlay && !tile.outside}
					<Span class="map-label absolute inset-0 flex items-center justify-center font-mono text-stone-500">{tile.key}</Span>
				{/if}
				{#if flagged.has(tile.key)}
					<Span class="pointer-events-none absolute top-1 right-1 text-red-800"><TriangleAlert size={16} fill="white"/></Span>
				{/if}
			</Div>
		{/each}
	</Div>
	{#if overlay}
		<Div class="pointer-events-none absolute border-2 border-dashed border-amber-700/80" style={'inset:' + (radius - 1) * 100 / side + '%'} />
		<Div class="pointer-events-none absolute border-2 border-emerald-950 shadow-[inset_0_0_0_1px_white]" style={'inset:' + radius * 100 / side + '%'} />
	{/if}
</Div>

<style>
	:global(.atlas-surface) {
		background: repeating-linear-gradient(135deg,#ebece5 0 5px,#e5e7de 5px 6px);
		cursor: grab;
		container-type: inline-size;
	}
	:global(.atlas-surface:active) { cursor: grabbing }
	:global(.map-label) { font-size: clamp(8px, 2cqw, 12px); max-width: 98%; overflow-wrap: anywhere }
</style>
