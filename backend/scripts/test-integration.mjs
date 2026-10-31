import { spawnSync } from 'node:child_process';

// Credentials remain in environment variables, never command-line arguments.
const result = spawnSync(process.execPath, ['node_modules/vitest/vitest.mjs', 'run', 'src/lib/server/world.integration.test.ts'], {
	stdio: 'inherit', env: { ...process.env, WWT_INTEGRATION: '1' }
});
process.exit(result.status ?? 1);
