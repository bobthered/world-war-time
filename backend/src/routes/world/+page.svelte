<script lang="ts">
	import { goto, invalidateAll } from '$app/navigation';
	import { A, Alert, Button, Div, Form, H1, H2, Input, Label, Main, P, Span } from 'sveltewind/components';
	import { ArrowDown, ArrowLeft, ArrowRight, ArrowUp, Crosshair, Minus, Plus, Map, Mountain, Grid2X2, Compass, Diamond } from '@lucide/svelte';
	import { REGIONS, HABITAT_COLORS, COORDINATE_LIMIT, coordinateKey } from '#lib/world.js';
	import WorldMap from './WorldMap.svelte';
	import type { PageProps } from './$types';

	let { data }: PageProps = $props();
	let busy = $state(false);
	let overlay = $state(true);
	let message = $state('');
	let target = $state('');
	const side = $derived(2 * data.radius + 1);
	const flagged = $derived(new Set(data.report?.issues.flatMap((issue) =>
		[coordinateKey(issue.point), ...(issue.neighbor ? [coordinateKey(issue.neighbor)] : [])])));
	const clamp = (n: number) => Math.min(COORDINATE_LIMIT, Math.max(-COORDINATE_LIMIT, n));
	function query(dx = 0, dy = 0, radius = data.radius, layer = data.layer) {
		return '?x=' + clamp(data.center.x + dx) + '&y=' + clamp(data.center.y + dy) + '&radius=' + radius + '&layer=' + layer;
	}
	function move(dx: number, dy: number) {
		if (dx || dy) void goto('/world' + query(dx, dy), { reset: false });
	}
	async function generate() {
		if (busy || !data.missing.length) return;
		busy = true;
		message = '';
		target = coordinateKey(data.center);
		const coordinates = data.missing;
		try {
			const response = await fetch('/api/quadrants/acquire', {
				method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ coordinates })
			});
			const result = await response.json();
			message = response.ok ? 'Acquired ' + result.recipes.length + ' quadrants for ' + target + '.'
				: result.error?.message || 'Acquisition failed. Retry is safe.';
		} catch { message = 'Acquisition interrupted. Retry is safe.'; }
		finally {
			try { await invalidateAll(); }
			catch { message = 'Refresh this area to verify the result.'; }
			finally { busy = false; }
		}
	}
</script>

<svelte:head><title>World atlas · World War Time</title></svelte:head>
<Main class="mx-auto max-w-[1260px] space-y-5 px-4 py-7 text-stone-800 sm:px-8">
	<Div class="flex flex-wrap items-center justify-between gap-4">
		<Div>
			<A href="/" class="text-xs font-semibold tracking-[.16em] text-emerald-800 uppercase no-underline">World War Time / Backend</A>
			<H1 class="mt-1 text-3xl font-semibold tracking-tight">World atlas</H1>
		</Div>
		{#key coordinateKey(data.center)}
			<Form method="GET" class="flex flex-wrap items-center gap-2">
				<Input type="hidden" name="radius" value={data.radius} />
				<Input type="hidden" name="layer" value={data.layer} />
				{#each ['x', 'y'] as axis}
					<Label class="flex items-center gap-2 text-sm uppercase" for={'center-' + axis}>{axis}</Label>
					<Input class="w-24 rounded-md bg-white p-2 font-mono text-sm" id={'center-' + axis} name={axis} type="number"
						value={axis === 'x' ? data.center.x : data.center.y} min={-COORDINATE_LIMIT} max={COORDINATE_LIMIT} step="1" required />
				{/each}
				<Button type="submit" class="rounded-md bg-stone-800 px-3 py-2 text-sm text-white hover:bg-stone-700">Go</Button>
				<A class="tool" title="Return to origin" aria-label="Return to origin" href={query(-data.center.x, -data.center.y)}><Crosshair size={17}/></A>
			</Form>
		{/key}
	</Div>
	{#if data.totals && data.report}
		{@const totals = data.totals}
		{@const report = data.report}
		<Div class="grid gap-5 lg:grid-cols-[minmax(0,1fr)_340px]">
			<Div class="min-w-0 self-start overflow-hidden rounded-xl border border-stone-200 bg-white">
				<Div class="flex flex-wrap items-center justify-between gap-2 p-3">
					<Div class="flex gap-1">
						<A class="tool" aria-current={data.layer === 'biomes' ? 'page' : undefined} href={query(0,0,data.radius,'biomes')} data-sveltekit-reset={false}><Map size={16}/> Biomes</A>
						<A class="tool" aria-current={data.layer === 'elevation' ? 'page' : undefined} href={query(0,0,data.radius,'elevation')} data-sveltekit-reset={false}><Mountain size={16}/> Elevation</A>
						<Button class="tool" aria-label="Toggle overlays" title="Toggle overlays" aria-pressed={overlay} onclick={() => overlay = !overlay}><Grid2X2 size={16}/></Button>
					</Div>
					<Div class="flex items-center gap-2 text-sm">
						<Button class="tool" aria-label="Zoom out" disabled={data.radius >= 4} onclick={() => goto(query(0,0,data.radius + 1), { reset: false })}><Minus size={16}/></Button>
						<Span class="font-mono">{side}×{side}</Span>
						<Button class="tool" aria-label="Zoom in" disabled={data.radius <= 1} onclick={() => goto(query(0,0,data.radius - 1), { reset: false })}><Plus size={16}/></Button>
					</Div>
				</Div>
				<WorldMap center={data.center} radius={data.radius} layer={data.layer} recipes={data.recipes} {flagged} {overlay} {move}/>
				<Div class="flex flex-wrap items-center justify-between gap-3 p-3 text-xs">
					<Div class="flex flex-wrap items-center gap-3">
						{#if data.layer === 'biomes'}
							<Span>Sector shares by address</Span>
							{#each REGIONS as biome, i}
								<Span class="flex items-center gap-1 capitalize"><Span class="size-3 rounded-sm" style={'background:' + HABITAT_COLORS[i]} />{biome}</Span>
							{/each}
						{:else}
							0 m <Span class="h-3 w-28 rounded-sm bg-gradient-to-r from-[#1f425b] to-[#ffde8b]" /> 8 m
						{/if}
						{#if overlay}<Span class="flex items-center gap-1"><Diamond size={13} fill="#f8cc77"/>Landmark</Span>{/if}
					</Div>
					<Div class="flex items-center gap-1">
						<Compass size={16}/> North up
						<Button class="tool" aria-label="West" disabled={data.center.x <= -COORDINATE_LIMIT} onclick={() => move(-1,0)}><ArrowLeft size={15}/></Button>
						<Button class="tool" aria-label="North" disabled={data.center.y >= COORDINATE_LIMIT} onclick={() => move(0,1)}><ArrowUp size={15}/></Button>
						<Button class="tool" aria-label="South" disabled={data.center.y <= -COORDINATE_LIMIT} onclick={() => move(0,-1)}><ArrowDown size={15}/></Button>
						<Button class="tool" aria-label="East" disabled={data.center.x >= COORDINATE_LIMIT} onclick={() => move(1,0)}><ArrowRight size={15}/></Button>
					</Div>
				</Div>
				<P class="px-4 pb-4 text-xs text-stone-600">Drag to pan or use the arrows. Select a generated quadrant to inspect it. Stripes mark unexplored land. Each square spans 800 m.</P>
			</Div>
			<Div class="min-w-0 space-y-4">
				<Div class="panel">
					<P class="eyebrow">Center · {data.center.x}, {data.center.y}</P>
					<H2 class="text-lg font-semibold">Discover nearby</H2>
					{#if report.issues.length}
						<P role="alert">Generation paused. Review the integrity issues below.</P>
					{:else if data.missing.length}
						<P>Generate {data.missing.length} missing {data.missing.length === 1 ? 'quadrant' : 'quadrants'} in the centered 3×3. {data.demo ? 'Recipes last for this demo session.' : 'This permanently saves their initial recipes.'}</P>
						<Div class="flex flex-wrap gap-1">
							{#each data.missing as point}<Span class="rounded bg-stone-100 px-2 py-1 font-mono text-xs">({point.x}, {point.y})</Span>{/each}
						</Div>
					{:else}
						<P>All in-bounds neighbors are generated. Pan to another area to expand the world.</P>
					{/if}
					<Button onclick={generate} disabled={busy || !data.missing.length} class="w-full rounded-md bg-emerald-900 py-3 text-white hover:bg-emerald-800 disabled:bg-stone-200 disabled:text-stone-500">
						{busy ? 'Acquiring…' : 'Generate missing quadrants'}
					</Button>
					{#if message && target === coordinateKey(data.center)}<P role="status">{message}</P>{/if}
				</Div>
				<Div class="panel">
					<P class="eyebrow">In view · {report.generated} of {report.capacity} generated</P>
					<H2 class="text-lg font-semibold">{report.status === 'passed' ? 'Boundaries match' : report.status === 'failed' ? 'Integrity issues' : 'No adjoining recipes'}</H2>
					<P>{report.edges} edges · {report.corners} diagonal pairs · {report.samples} samples</P>
					{#if report.samples}
						<P class="text-xs text-stone-600">Largest differences · {report.maxElevationDelta.toPrecision(3)} m elevation / {report.maxWeightDelta.toPrecision(3)} biome weight</P>
					{/if}
					{#each report.issues as issue}
						<P class="text-red-800"><A href={'/world/' + issue.point.x + '/' + issue.point.y}>{coordinateKey(issue.point)}</A>
						{#if issue.neighbor} ↔ <A href={'/world/' + issue.neighbor.x + '/' + issue.neighbor.y}>{coordinateKey(issue.neighbor)}</A>{/if}
						· {issue.reason}</P>
					{/each}
					<A href={'/api/world/diagnostics' + query()} data-sveltekit-reload>View diagnostic JSON</A>
				</Div>
				<Div class="panel">
					<P class="eyebrow">Entire world</P>
					<H2 class="text-lg font-semibold">{totals.recipes} quadrants · {totals.areaKm2.toFixed(2)} km²</H2>
					<P>{totals.placements} placements · {totals.sites} support sites</P>
					{#if totals.recipes}
						<P class="font-mono text-xs">X {totals.minX} … {totals.maxX} / Y {totals.minY} … {totals.maxY}</P>
						<P class="text-xs">First discovery · {totals.first?.slice(0,10)} UTC<br/>Latest discovery · {totals.latest?.slice(0,10)} UTC</P>
					{:else}
						<P>No quadrants generated yet.</P>
					{/if}
					<A href="/api/world/stats" data-sveltekit-reload>View statistics JSON</A>
				</Div>
			</Div>
		</Div>
	{:else}
		<Alert role="alert" variants={['warning']}>{data.problem}</Alert>
		<Button onclick={() => invalidateAll()}>Retry inspection</Button>
	{/if}
</Main>
<style>
	:global(.panel) { background: white; border: 1px solid #e7e5e4; border-radius: 12px; padding: 20px; font-size: 14px; overflow-wrap: anywhere }
	:global(.panel > * + *) { margin-top: 10px }
	:global(.panel .eyebrow) { font-size: 11px; color: #54675d; text-transform: uppercase; letter-spacing: .1em; font-weight: 700 }
	:global(.tool) { display: inline-flex; align-items: center; justify-content: center; gap: 6px; min-width: 32px; padding: 8px; border-radius: 6px; background: #f5f5f4; font-size: 13px; color: #292524; text-decoration: none }
	:global(.tool:hover) { background: #e7e5e4 }
	:global(.tool[aria-current=page]), :global(.tool[aria-pressed=true]) { background: #134e4a; color: white }
	:global(.tool:disabled) { opacity: .4 }
</style>
