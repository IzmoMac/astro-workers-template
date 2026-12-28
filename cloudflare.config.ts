import { defineConfig } from 'cf/config';
import pkg from './package.json' with { type: 'json' };

// Worker configuration (replaces wrangler.jsonc since @astrojs/cloudflare v15).
// The adapter fills in the entrypoint and the ASSETS and IMAGES bindings.
//
// Bindings go in `env`. IDs of Terraform-managed resources come from
// TF_OUT_* variables, which CI sets from the outputs in infra/outputs.tf.
// The all-zero fallback is fine for local dev and tests, and makes a remote
// deploy without the variable fail instead of silently auto-provisioning an
// untracked resource. `!isPreview &&` keeps production storage out of
// pull request previews. Example (import `bindings` from 'cf/config' too):
//
//   env: {
//     DB: !isPreview && bindings.d1({
//       id: process.env.TF_OUT_D1_DATABASE_ID || '00000000-0000-0000-0000-000000000000',
//     }),
//   },
//
// See infra/README.md "Wiring a Terraform-provisioned ID into
// cloudflare.config.ts".
export default defineConfig({
	worker: {
		// Single source of truth for the project name is package.json.
		name: pkg.name,
		compatibilityDate: '2026-12-15',
		compatibilityFlags: ['global_fetch_strictly_public'],
		observability: { enabled: true },
	},
});
