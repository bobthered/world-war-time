<script lang="ts">
	import favicon from '#lib/assets/favicon.svg';
	import '../app.css';
	import { theme } from 'sveltewind/theme';
	import { classic } from 'sveltewind/themes';
	import { P } from 'sveltewind/components';
	import type { LayoutProps } from './$types';

	let { children, data }: LayoutProps = $props();
	theme.set.theme(structuredClone(classic));
</script>

<svelte:head>
	<link rel="icon" href={favicon} />
</svelte:head>

{#if data.demo}
	<P class="bg-amber-100 px-4 py-3 text-center text-sm text-amber-950">Temporary demo · This world is discarded when you stop the server. Atlas is disconnected.</P>
{/if}
{@render children()}
