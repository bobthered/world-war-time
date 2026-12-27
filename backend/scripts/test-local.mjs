import { MongoMemoryServer } from 'mongodb-memory-server-core';
import { spawn } from 'node:child_process';
import { once } from 'node:events';

// Keep the server alive across application restarts. Its temporary files belong to this test only.
const mongo = await MongoMemoryServer.create({ binary: { version: '7.0.24' }, instance: { ip: '127.0.0.1' } });
try {
	const suites = process.argv.includes('--browser-only')
		? [['scripts/test-http.mjs', '--browser']]
		: [['scripts/test-integration.mjs'], ['scripts/test-http.mjs'], ['scripts/test-http.mjs', '--browser'], ['scripts/demo.mjs', '--verify']];
	for (const args of suites) {
		const child = spawn(process.execPath, args, {
			env: { ...process.env, MONGODB_URI: mongo.getUri() }, stdio: 'inherit'
		});
		const [code] = await once(child, 'exit');
		if (code !== 0) { process.exitCode = 1; break; }
	}
} finally {
	await mongo.stop();
}
