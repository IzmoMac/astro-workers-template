import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

// Runs *.worker.test.ts files inside the actual Workers runtime (workerd via
// Miniflare), not a Node mock — for testing Worker/API logic against real
// bindings, loaded from cloudflare.config.ts (`config: true`). Astro component tests use vitest.astro.config.ts instead, since
// this pool can't run the Astro Container API.
export default defineConfig({
	plugins: [cloudflareTest({ config: true })],
	test: {
		include: ['src/**/*.worker.test.ts']
	}
});
