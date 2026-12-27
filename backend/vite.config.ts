import adapter from '@sveltejs/adapter-node';
import tailwindcss from '@tailwindcss/vite';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig, loadEnv } from 'vite';

export default defineConfig(({ command, mode }) => ({
	plugins: [
		tailwindcss(),
		sveltekit({
			paths: {
				origin: mode === 'browser-test' ? 'http://127.0.0.1:43128' : command === 'build'
					? loadEnv(mode, process.cwd(), 'ORIGIN').ORIGIN || 'http://127.0.0.1:3000'
					: undefined
			},
			compilerOptions: {
				// Force runes mode for the project, except for libraries. Can be removed in svelte 6.
				runes: ({ filename }) =>
					filename.split(/[/\\]/).includes('node_modules') ? undefined : true
			},

			adapter: adapter({ out: mode === 'browser-test' ? 'build-browser' : 'build' })
		})
	]
}));
