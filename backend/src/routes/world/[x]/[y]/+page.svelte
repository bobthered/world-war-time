<script lang="ts">
	import { A, Badge, H1, Main, P, Pre } from 'sveltewind/components';
	import type { PageProps } from './$types';
	let { data }: PageProps = $props();
</script>
<svelte:head><title>Quadrant {data.recipe.coordinate.x}, {data.recipe.coordinate.y}</title></svelte:head>
<Main class="mx-auto max-w-5xl space-y-5 px-6 py-10">
	<A href={`/world?x=${data.recipe.coordinate.x}&y=${data.recipe.coordinate.y}`}>Back to atlas</A>
	<H1 class="text-3xl font-semibold">Quadrant {data.recipe.coordinate.x}, {data.recipe.coordinate.y}</H1>
	<Badge>Read-only recipe</Badge>
	<P>Generated {data.recipe.createdAt}. Personal timeline changes belong to the client.</P>
	<A href={`/api/quadrants/${data.recipe.coordinate.x}/${data.recipe.coordinate.y}`}>View JSON API response</A>
	<Pre class="max-h-[70vh] overflow-auto rounded-lg bg-white p-5 text-xs">{JSON.stringify(data.recipe, null, 2)}</Pre>
</Main>
