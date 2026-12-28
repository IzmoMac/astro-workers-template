// @ts-check
import { defineConfig } from 'astro/config';

import cloudflare from '@astrojs/cloudflare';

// https://astro.build/config
export default defineConfig({
  adapter: cloudflare(),
  // Off by default: otherwise the adapter adds a SESSION KV binding whether or
  // not the app uses sessions. To use Astro.session, remove this line and
  // follow "Enabling sessions" in infra/README.md.
  session: false,
});
