<script lang="ts">
	import { A, Badge, Card, Div, H1, H2, Main, P, Pre, Span } from 'sveltewind/components';
	import { page } from '$app/state';
	import { BIOMES, BIOME_COLORS } from '#lib/world.js';
	import type { PageProps } from './$types';
	let { data }: PageProps = $props();
	const recipe = $derived(data.recipe);
	const point = $derived(recipe.coordinate);
	const radius = $derived(Number(page.url.searchParams.get('radius')));
	const layer = $derived(page.url.searchParams.get('layer') === 'elevation' ? 'elevation' : 'biomes');
</script>

<svelte:head><title>Quadrant {point.x}, {point.y} · World War Time</title></svelte:head>
<Main class="mx-auto max-w-5xl space-y-6 px-5 py-10">
	<A href={'/world?x=' + point.x + '&y=' + point.y + '&radius=' + ([1,2,3,4].includes(radius) ? radius : 2) + '&layer=' + layer}>← Center atlas here</A>
	<Div class="flex flex-wrap items-center gap-4">
		<H1 class="text-3xl font-semibold">Quadrant {point.x}, {point.y}</H1>
		<Badge>Read-only recipe</Badge>
	</Div>
	<P>Generated {recipe.createdAt.slice(0,19).replace('T',' ')} UTC · Level {recipe.difficulty.level} · {recipe.dimensions.width} × {recipe.dimensions.height} m</P>
	<Div class="grid gap-4 md:grid-cols-2">
		<Card class="space-y-3 bg-white p-6">
			<H2 class="text-lg font-semibold">Terrain at center</H2>
			<P>{data.sample.elevation.toFixed(2)} m elevation · {recipe.terrain.sites.length} support sites</P>
			{#each BIOMES as biome}
				<Div class="flex items-center gap-2 text-sm capitalize">
					<Span class="size-3 rounded-sm" style={'background:' + BIOME_COLORS[biome]}/>
					{biome} · {(100 * data.sample.weights[biome]).toFixed(2)}%
				</Div>
			{/each}
		</Card>
		<Card class="min-w-0 space-y-3 bg-white p-6">
			<H2 class="text-lg font-semibold">Placements and assets</H2>
			{#each recipe.placements as item}
				<P>{item.kind} · ({item.x}, {item.y}) m · {item.blocking ? 'Blocking' : 'Walkable'}</P>
				<P class="break-all font-mono text-xs">{item.id}</P>
			{/each}
			{#each data.assets as asset}
				<A href={asset.url} download>{asset.id} · revision {asset.revision} · {asset.bytes} bytes</A>
				<P class="break-all font-mono text-xs">SHA-256 {asset.sha256}</P>
			{/each}
		</Card>
	</Div>
	<Div class="flex flex-wrap justify-between gap-3">
		<H2 class="text-lg font-semibold">{recipe.generator} · schema v{recipe.schemaVersion}</H2>
		<A href={'/api/quadrants/' + point.x + '/' + point.y} data-sveltekit-reload>Open raw JSON</A>
	</Div>
	<Pre class="max-h-[60vh] overflow-auto rounded-lg bg-white p-5 text-xs">{JSON.stringify(recipe, null, 2)}</Pre>
</Main>
