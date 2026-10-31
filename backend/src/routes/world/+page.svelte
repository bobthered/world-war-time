<script lang="ts">
	import { invalidateAll } from '$app/navigation';
	import { A, Alert, Badge, Button, Card, Div, H1, H2, Input, Label, Main, P } from 'sveltewind/components';
	import { COORDINATE_LIMIT } from '#lib/world.js';
	import WorldMap from './WorldMap.svelte';
	import type { PageProps } from './$types';
	let { data }: PageProps = $props();
	let busy = $state(false);
	let message = $state('');
	async function generate() {
		if (busy || !data.missing.length) return;
		busy = true; message = '';
		const coordinates = [...data.missing];
		try {
			const response = await fetch('/api/quadrants/acquire', {
				method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ coordinates })
			});
			const result = await response.json();
			message = response.ok ? `Acquired ${result.recipes.length} requested quadrants.` : result.error?.message || 'Acquisition failed. Retry is safe.';
		} catch { message = 'Acquisition interrupted. Retry is safe.'; }
		finally { try { await invalidateAll(); } finally { busy = false; } }
	}
</script>

<svelte:head><title>World atlas · World War Time</title></svelte:head>
<Main class="mx-auto max-w-6xl space-y-6 px-6 py-10">
	<A href="/">Backend setup</A>
	<Div class="flex flex-wrap items-center justify-between gap-4"><H1 class="text-3xl font-semibold">World atlas</H1><Badge>Immutable starting world</Badge></Div>
	<P>Browse generated quadrants. Blank areas remain ungenerated until explicitly requested. North is up.</P>
	<form method="GET" class="flex flex-wrap items-end gap-3">
		<Div><Label for="center-x">Center X</Label><Input id="center-x" name="x" type="number" value={data.center.x} min={-COORDINATE_LIMIT} max={COORDINATE_LIMIT} step="1" required /></Div>
		<Div><Label for="center-y">Center Y</Label><Input id="center-y" name="y" type="number" value={data.center.y} min={-COORDINATE_LIMIT} max={COORDINATE_LIMIT} step="1" required /></Div>
		<Button type="submit">Inspect area</Button>
	</form>
	{#if data.unavailable}<Alert role="status" variants={['warning']}>World storage unavailable. Check the Atlas connection on the setup page.</Alert>{/if}
	<Div class="grid gap-6 md:grid-cols-[2fr_1fr]">
		<WorldMap center={data.center} recipes={data.recipes} />
		<Card class="space-y-4 self-start bg-white p-6">
			<H2 class="text-xl font-semibold">Discover nearby</H2>
			<P>{data.missing.length} ungenerated quadrants in this center's 3×3 neighborhood.</P>
			<P class="text-sm text-stone-600">Only the coordinates listed below will be sent. Existing recipes remain unchanged.</P>
			<P class="font-mono text-sm">{data.missing.map((p) => `(${p.x}, ${p.y})`).join(' ') || 'No missing coordinates.'}</P>
			<Button onclick={generate} disabled={busy || data.unavailable || !data.missing.length} variants={['primary']}>{busy ? 'Acquiring…' : 'Generate missing quadrants'}</Button>
			{#if message}<Alert role="status">{message}</Alert>{/if}
			<P class="text-xs text-stone-500">Prototype: 800 m quadrants, difficulty 1, meadow / forest / rare heath. Colors show blended biome weights; grid lines are inspection overlays.</P>
		</Card>
	</Div>
	<Div class="flex flex-wrap gap-4">
		{#if data.center.x > -COORDINATE_LIMIT}<A href={`?x=${data.center.x - 1}&y=${data.center.y}`}>← West</A>{/if}
		{#if data.center.x < COORDINATE_LIMIT}<A href={`?x=${data.center.x + 1}&y=${data.center.y}`}>East →</A>{/if}
		{#if data.center.y > -COORDINATE_LIMIT}<A href={`?x=${data.center.x}&y=${data.center.y - 1}`}>↓ South</A>{/if}
		{#if data.center.y < COORDINATE_LIMIT}<A href={`?x=${data.center.x}&y=${data.center.y + 1}`}>North ↑</A>{/if}
	</Div>
</Main>
