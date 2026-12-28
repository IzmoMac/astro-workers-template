# Project conventions

This file is read automatically at the start of every Claude Code session in this
repo. Keep it accurate — outdated conventions here are worse than none.

## Stack

- **Package manager**: pnpm, never `npm` or `yarn`. The template is a single
  package at the repo root — see "If a project becomes a monorepo" below.
- **Frontend**: Astro (islands architecture) with plain CSS, deployed as a
  Cloudflare Worker via `@astrojs/cloudflare`.
- **API**: Astro endpoints in the same Worker, TypeScript, `cf` (the Cloudflare
  CLI) for deploys.
- **Optional, not installed**: Tailwind CSS v4 and React. Add them only when a
  project needs them, following the sections below.
- **Infra as code**: Terraform for Cloudflare resources (D1, KV, R2, Durable
  Objects, Zero Trust Access apps/policies), under `/infra`.
- **Data residency**: storage defaults to the EU for this template — see
  "Storage defaults to EU" in `infra/README.md` before adding a D1
  database, R2 bucket, KV namespace, or Durable Object.

## Package manager & scripts

- Scripts run from the repo root: `pnpm dev`, `pnpm build`, `pnpm test`.
- Never run `npm install` anywhere in this repo — it will create a conflicting
  `package-lock.json` alongside `pnpm-lock.yaml`. If you see one, delete it.
- Lockfile changes are real changes — don't run `pnpm install` speculatively;
  only when a dependency was actually added/changed.

## Styling: plain CSS by default

- Put component styles in a scoped `<style>` block in the `.astro` file.
- Put shared design tokens (colors, spacing, fonts) in CSS custom properties
  with semantic names (e.g. `--color-brand-500`) in `src/styles/global.css`,
  imported once in `src/layouts/Layout.astro`. Create the file when the first
  shared token is needed. Don't scatter raw hex values through components.
- Use modern CSS before reaching for a library or JavaScript: nesting, grid,
  container queries, `:has()`, scroll-driven animations, view transitions.
- Respect `prefers-reduced-motion` for anything that moves.

### If a project adds Tailwind (v4)

Ask first, then pick one approach per project rather than mixing them.

- Config is **CSS-first** — there is no `tailwind.config.js`. All design tokens
  (colors, spacing, breakpoints, fonts) live in `@theme` blocks inside
  `src/styles/global.css` instead of custom properties. Don't create a JS/TS
  Tailwind config file.
- Import Tailwind once, in the base layout only:
  `src/layouts/Layout.astro` imports `../styles/global.css`. Don't
  re-import it per-page.
- Use the official `@tailwindcss/vite` plugin (`vite.plugins` in
  `astro.config.mjs`) — **never** add `@astrojs/tailwind`,
  it's the deprecated v3 integration and will conflict.
- Scoped `<style>` blocks inside `.astro` files that use `@apply` need
  `@reference "tailwindcss";` at the top of the block, or the build won't
  resolve the tokens.
- Prefer utility classes directly in markup over `@apply` — only reach for
  `@apply` when the same utility combo repeats 3+ times in one component.
- Custom tokens go in `@theme` using semantic names tied to the design
  (e.g. `--color-brand-500`), not raw hex values scattered through markup.

## Astro components vs React islands

Default to plain Astro components (zero JS shipped), with a small `<script>`
for simple interactivity. Only add React (`pnpm astro add react`) and use an
island when the component genuinely needs client-side state, effects, or
interactivity Astro can't express declaratively.

- `client:visible` — default choice for interactive-but-not-critical UI
  (below the fold, non-blocking).
- `client:load` — only for above-the-fold interactivity that must be ready
  immediately (e.g. a login form).
- `client:only="react"` — for a genuinely SPA-like sub-app (e.g. an invoice
  editor with heavy client state) that shouldn't be SSR'd at all.
- Don't wrap a whole page in a React island just because one widget on it is
  interactive — isolate the island to the smallest component that needs it.

## Cloudflare Workers

- `astro dev` runs in workerd with local versions of the bindings (KV, D1, R2,
  Durable Objects), so no separate Worker dev server is needed.
- Worker config lives in `cloudflare.config.ts`. The Worker name comes from
  `package.json`. Deploy with `cf` (`pnpm run deploy`), not `wrangler`.
- `Env` types are generated into `.cloudflare/types` (gitignored) by dev,
  build and `pnpm cf-typegen`. Read bindings with
  `import { env } from 'cloudflare:workers'` — `Astro.locals.runtime` no
  longer exists.
- Secrets are set via `cf workers secrets update <NAME> --worker <worker>`,
  never committed, never placed in `.dev.vars` if the repo is public. Declare
  them in `cloudflare.config.ts` as `bindings.secret()`.
- Cloudflare resources for this project (D1 databases, KV namespaces, R2
  buckets, Zero Trust Access apps/policies, etc.) go through Terraform in
  `/infra`, not created ad hoc via the dashboard, API, or `cf` create
  commands — so changes are reviewable and reproducible.
- A binding without an ID gets auto-provisioned by `cf deploy`, untracked by
  Terraform. Always read the ID from `TF_OUT_<OUTPUT NAME>` with an all-zero
  fallback — see "Wiring a Terraform-provisioned ID into
  cloudflare.config.ts" in `infra/README.md`.
- Sessions are off (`session: false` in `astro.config.mjs`), because the
  adapter otherwise adds a KV binding to every build. To use `Astro.session`,
  follow "Enabling sessions" in `infra/README.md`.
- New storage resources default to EU jurisdiction — D1, R2 and KV via
  `var.storage_jurisdiction` in `main.tf`, Durable Objects via
  `.jurisdiction("eu")` at the call site in application code (no
  infra-level setting exists). See "Storage defaults to EU" in
  `infra/README.md`.
- `terraform apply` cannot be run from a Claude Code cloud/remote session
  (provider plugin install needs GitHub API access this environment
  restricts) — it must run from CI or a local/devcontainer session. See
  `infra/README.md`.

## TypeScript

- Strict mode is on. Don't add `any` to silence an error — fix the type or
  ask before widening it.
- Share types between endpoints and pages by importing them from one module —
  don't duplicate interface definitions.

## If a project becomes a monorepo

Only split when there's a second deployable (e.g. a separate API Worker). Then
use pnpm workspaces with `apps/*` and `packages/*`, run scripts through
filters (`pnpm --filter @app/web dev`), and put types shared between apps in
`packages/shared-types`. CI, `infra/` and the `init-template` skill assume a
single root package, so update them in the same change.

## Testing

- **Default to TDD (red → green → refactor) for new features and bug fixes**,
  not just when asked — use the `tdd` skill. Agree the seams under test with
  the user before writing tests; don't write tests against unconfirmed seams.
- Two separate Vitest configs, because Worker logic and Astro components need
  different runtimes:
  - `*.worker.test.ts` — runs inside the real Workers runtime (workerd via
    Miniflare, `@cloudflare/vitest-plugin`), config in
    `vitest.worker.config.ts`. Use for API routes, bindings, anything that
    needs the actual Workers environment. Don't mock bindings — test against
    the real runtime this pool gives you.
  - Every other `*.test.ts` — runs under Node via `vitest.astro.config.ts`,
    which uses the Astro Container API (`astro/container`) to render
    `.astro` components. This config intentionally skips `astro.config.mjs`
    (`configFile: false`), since loading the `@astrojs/cloudflare` adapter
    crashes under plain Vitest — don't remove that flag to "fix" a missing
    adapter feature in a component test; the adapter isn't meant to be
    reachable there.
- Run everything: `pnpm test`. Run one pool: `pnpm test:worker` /
  `pnpm test:astro`.
- CI (`.github/workflows/main.yml`) runs `pnpm test` before `pnpm build` on
  every push to main — a failing test blocks deploy.
- Pull requests deploy a preview Worker via `.github/workflows/preview.yml`
  (see README.md "Preview deployments"). Storage bindings must be guarded with
  `isPreview` in `cloudflare.config.ts` — nothing strips them automatically.
  Don't "fix" a preview by pointing it at production D1/R2/KV.
- The deploy and Terraform jobs are gated behind a `check-project-name` job
  that reads `package.json`'s `name` field: while it's still the placeholder
  `astro-workers-template`, both jobs are skipped (not failed). Run the
  `init-template` skill to clear the gate before CI will actually deploy.

## Skills

- This repo ships with a pinned skill set in `skills-lock.json`. Run
  `npx skills experimental_install --yes` after cloning (the devcontainer's
  `post-create.sh` already does this).
- If a task needs a capability not covered by an installed skill, say so
  rather than improvising — I'd rather add the skill than get inconsistent
  one-off behavior.

## What NOT to do

- Don't add `@astrojs/tailwind` (deprecated, v3-only).
- Don't create `tailwind.config.js` — v4 config is CSS-only.
- Don't run bare `npm`/`yarn` commands.
- Don't create Cloudflare resources (Access apps/policies, D1/KV/R2/etc.)
  outside Terraform — including letting `cf deploy` auto-provision a binding
  that has no ID.
- Don't add a `wrangler.jsonc`/`wrangler.toml` or the `wrangler` CLI — the
  adapter doesn't read Wrangler config since v15.
- Don't widen TypeScript types to `any` to make an error go away.
- Don't hydrate a whole page as a React island for one interactive widget.
- Don't skip TDD for new features/fixes without asking first.
- Don't mock Workers bindings in `*.worker.test.ts` — that pool runs against
  the real Workers runtime specifically so you don't have to.

## Open questions to confirm before big changes

- New Worker bindings (D1, KV, R2, Durable Objects) — the *mechanism* is
  settled (Terraform resource in `/infra` + CI passes the generated ID to
  `cloudflare.config.ts`, see "Cloudflare Workers" above), but still
  confirm the binding *name* before adding, so `cloudflare.config.ts` stays
  consistent across services.
- Adding Tailwind, React, or a second package — they're optional here, so
  confirm the project wants them.

## Development

When starting the dev server, use background mode:

```
astro dev --background
```

Manage the background server with `astro dev stop`, `astro dev status`, and `astro dev logs`.

## Documentation

Full documentation: https://docs.astro.build

Consult these guides before working on related tasks:

- [Adding pages, dynamic routes, or middleware](https://docs.astro.build/en/guides/routing/)
- [Working with Astro components](https://docs.astro.build/en/basics/astro-components/)
- [Using React, Vue, Svelte, or other framework components](https://docs.astro.build/en/guides/framework-components/)
- [Adding or managing content](https://docs.astro.build/en/guides/content-collections/)
- [Adding styles or using Tailwind](https://docs.astro.build/en/guides/styling/)
- [Supporting multiple languages](https://docs.astro.build/en/guides/internationalization/)

# UI Design Rules for Coding Agents

Look at UI.md for Design Rules.
