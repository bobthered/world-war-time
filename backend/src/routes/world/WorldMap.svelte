<script lang="ts">
	import { A, Div, P } from 'sveltewind/components';
	import { BIOMES, QUADRANT_METERS, sampleTerrain, type Coordinate, type Recipe } from '#lib/world.js';
	let { center, recipes }: { center: Coordinate; recipes: Recipe[] } = $props();
	const rgb = { meadow: [154, 184, 117], forest: [50, 101, 84], heath: [180, 144, 173] };
	const size = 12;
	let tiles = $derived.by(() => Array.from({ length: 25 }, (_, index) => {
		const point = { x: center.x + index % 5 - 2, y: center.y + 2 - Math.floor(index / 5) };
		const recipe = recipes.find((r) => r.coordinate.x === point.x && r.coordinate.y === point.y);
		const pixels = recipe ? Array.from({ length: size * size }, (_, i) => {
			const px = i % size;
			const py = Math.floor(i / size);
			const { weights } = sampleTerrain(recipe, (point.x + (px + 0.5) / size) * QUADRANT_METERS, (point.y + 1 - (py + 0.5) / size) * QUADRANT_METERS);
			return { x: px, y: py, fill: `rgb(${[0, 1, 2].map((axis) => Math.round(BIOMES.reduce((sum, biome) => sum + weights[biome] * rgb[biome][axis], 0))).join(',')})` };
		}) : [];
		return { point, recipe, pixels };
	}));
</script>

<Div class="grid grid-cols-5 gap-px overflow-hidden rounded-lg border border-stone-300 bg-stone-300">
	{#each tiles as tile (`${tile.point.x},${tile.point.y}`)}
		<Div class="relative aspect-square bg-stone-100">
			{#if tile.recipe}
				<A href={`/world/${tile.point.x}/${tile.point.y}`} class="absolute inset-0 block p-0" aria-label={`Inspect quadrant ${tile.point.x}, ${tile.point.y}`}>
					<svg viewBox={`0 0 ${size} ${size}`} class="h-full w-full" aria-hidden="true" shape-rendering="crispEdges">
						{#each tile.pixels as pixel}<rect x={pixel.x} y={pixel.y} width="1" height="1" fill={pixel.fill} />{/each}
					</svg>
					<span class="absolute bottom-1 left-1 rounded bg-white/85 px-1 text-xs text-stone-900">{tile.point.x}, {tile.point.y}</span>
				</A>
			{:else}
				<P class="flex h-full items-center justify-center text-xs text-stone-400">{tile.point.x}, {tile.point.y}</P>
			{/if}
		</Div>
	{/each}
</Div>
