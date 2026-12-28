---
name: init-template
description: Initialize this Astro + Cloudflare Workers template for a new project by renaming it away from the placeholder "astro-workers-template" name. Use when the user says they're starting a new project from this template, wants to rename the template, or asks to "init"/"initialize" the repo.
---

# Initialize Template

This repo starts life as a clone of a generic template. Before real work begins,
the placeholder project name needs to be replaced. `package.json` is the single
source of truth: `cloudflare.config.ts` reads the Worker name from it.

## 1. Find the current placeholder name

Don't hardcode `astro-workers-template` — read it from `package.json`'s `name`
field so this skill still works correctly if it's ever run again on a repo
that was already renamed once (e.g. copied to spin up a second project).

```
CURRENT_NAME=$(node -p "require('./package.json').name")
```

Then find every file that references it:

```
grep -rIl "$CURRENT_NAME" . --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=.cloudflare --exclude-dir=.astro
```

Expect `package.json`, plus the CI gate in `.github/workflows/` and the docs
that describe it (README.md, AGENTS.md, this skill). Leave the gate and docs as
they are: the gate works by comparing against the placeholder. Report any other
matches to the user before proceeding — don't silently skip them.

## 2. Ask for the new name

Always ask interactively — never infer the name from context or take it as a
pre-supplied argument without confirming.

Ask what the new project should be called. Once you have an answer, derive:

- **slug**: lowercase, digits and hyphens only, no leading/trailing hyphen,
  no consecutive hyphens (e.g. `my-cool-app`). This is what goes in
  `package.json`'s `name`, which is also the Worker name. Cloudflare Worker
  names and npm package names both require this shape — if the user's answer
  doesn't already fit it, normalize it (`My Cool App` → `my-cool-app`) and
  confirm the derived slug with them before writing anything.
- **title**: a human-readable version for display text (e.g. `My Cool App`).

## 3. Apply the rename

Replace `CURRENT_NAME` with the new slug in:

- `package.json` — the `"name"` field. This is also the Worker name Cloudflare
  deploys under, so it determines the `*.workers.dev` URL. Flag this to the
  user: if a Worker was already deployed under the old name, renaming here
  does not rename or delete that existing Worker — it starts a **new** one on
  the next deploy. If they need the old one removed, that's a separate,
  explicit action (don't do it as part of this skill).
- Any other file from step 1 that uses the name as an identifier.

Also update `src/layouts/Layout.astro`'s `<title>` tag (currently
`Astro Basics`, the stock Astro-starter placeholder) to the new **title**.

Use `Edit`, not a blind find-and-replace script — review each match, since a
generic slug could theoretically collide with unrelated text.

## 4. Verify

- Re-run the grep from step 1 to confirm the old name only remains in the CI
  gate and the docs that describe it.
- Run `pnpm build` and `pnpm test` to make sure nothing broke.
- Show the user a summary of what changed (`git diff --stat` is enough) and
  stop there — do not commit on their behalf.

Note: `.github/workflows/main.yml` has a `check-project-name` job that skips
the deploy and Terraform jobs while `package.json`'s `name` is still
`astro-workers-template`. Renaming it here is what clears that gate — no
separate CI change is needed.
