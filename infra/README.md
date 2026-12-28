# Infra (Terraform)

Cloudflare resources for this project — D1 databases, KV namespaces, R2
buckets, Durable Objects, and Zero Trust Access apps/policies once
auth-gated routes exist — live here as Terraform, not created ad hoc via
the dashboard or `cf d1`/`cf kv`/`cf r2` create commands.
See the root `CLAUDE.md`. This is currently a **skeleton**: `main.tf` has
no resources yet, add them there as the project needs them.

State is stored in a Cloudflare R2 bucket (S3-compatible), so it survives
between local runs and CI runs. Nothing here provisions that bucket —
create it once, manually, before the first `terraform init` (chicken-and-egg:
Terraform needs a backend to exist before it can manage anything).

**One bucket can hold state for multiple projects cloned from this
template.** Isolation comes from the state file's `key` (path) inside the
bucket, not from having a separate bucket per project — `provider.tf`
deliberately doesn't hardcode a key. `init.sh` and the CI workflow both
derive it from `package.json`'s `name` (`<project>/terraform.tfstate`), so
as long as each project was renamed via the `init-template` skill, they
won't collide. Override with `TF_STATE_KEY` if you want something else.
Reusing a bucket just means step 1 below only needs doing once per
Cloudflare account, not once per project.

## Storage defaults to EU

This template defaults new projects' data residency to the EU. What that
means per resource type:

- **D1**: the commented example in `main.tf` sets `jurisdiction =
  var.storage_jurisdiction` (default `"eu"`, declared in `variables.tf`).
  Restricting jurisdiction on a `cloudflare_d1_database` guarantees the
  database's data stays in-region — set it when you uncomment the example
  rather than dropping it.
- **R2**: same pattern — the commented `cloudflare_r2_bucket` example in
  `main.tf` sets both `location = "weur"` (best-effort initial placement)
  and `jurisdiction = var.storage_jurisdiction`. `jurisdiction` is the real
  guarantee; `location` only nudges where the bucket is created. The
  Terraform state bucket itself (see "One-time setup" below) is already
  created with an EU jurisdiction and everything here assumes that.
- **KV**: same pattern — `jurisdiction = var.storage_jurisdiction` on
  `cloudflare_workers_kv_namespace` (needs provider 5.30 or later). It can
  only be set when the namespace is created.
- **Durable Objects**: there's no Terraform resource for a DO namespace —
  it's created on deploy from the class declared under `exports` in
  `cloudflare.config.ts`. Jurisdiction is
  instead a runtime call in application code: `env.MY_DO.jurisdiction("eu")`
  before deriving an ID (e.g. `.idFromName(...)` /
  `.newUniqueId(...)`), on every code path that creates or looks up a
  Durable Object for this project. See [Durable Objects: Jurisdictional
  restrictions](https://developers.cloudflare.com/durable-objects/reference/data-location/#restrict-durable-objects-to-a-jurisdiction).

`var.storage_jurisdiction` exists so all Terraform-managed storage shares
one override point — change it in `variables.tf` if a project has an
explicit reason to store data outside the EU, rather than hardcoding
`"eu"` per resource.

## One-time setup (per Cloudflare account)

1. Create the state bucket:
   ```
   pnpm exec cf r2 buckets create --name <project>-tfstate --cf-r2-jurisdiction eu
   ```
   `init.sh` and `.github/workflows/main.yml` assume an EU jurisdiction
   bucket (endpoint `<account-id>.eu.r2.cloudflarestorage.com`). Update the
   endpoint in both files if yours isn't jurisdiction-restricted (plain
   `<account-id>.r2.cloudflarestorage.com`). `region` is always `"auto"`
   regardless of jurisdiction — R2's S3-compatible API only accepts
   `wnam`/`enam`/`weur`/`eeur`/`apac`/`oc`/`auto`, not `"eu"`.
2. Create an R2 API token scoped to that bucket (Cloudflare dashboard →
   R2 → **Manage R2 API Tokens** → Create API Token → Object Read & Write,
   scoped to `<project>-tfstate`). Save the Access Key ID and Secret Access
   Key it gives you — shown once.
3. Add these as **GitHub repo secrets** (Settings → Secrets and variables →
   Actions) so `.github/workflows/main.yml` can run `terraform apply` on
   push to main:
   - `CLOUDFLARE_API_TOKEN` — Cloudflare API token for the provider itself.
     Scope it to whatever resource types `main.tf` actually manages (e.g.
     D1: Edit, Zero Trust Access: Edit). Same token is also used for
     `cf deploy` in CI (and `cf d1 migrations apply`, once a
     project has D1 migrations), so it needs Workers Scripts: Edit and
     D1: Edit for those too — or use a separate narrower token, your call.
   - `CLOUDFLARE_ACCOUNT_ID`
   - `TF_STATE_BUCKET` — the bucket name from step 1.
   - `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY` — from step 2.

   `./infra/set-github-secrets.sh` sets all five via `gh secret set` —
   picks up values already in your shell env (see "Running locally" below),
   prompts with hidden input for anything missing, and pushes nothing to
   the repo. Requires `gh auth login` first. Pass `owner/repo` as an
   argument if it can't infer the repo from the current git remote.

## Wiring a Terraform-provisioned ID into cloudflare.config.ts

Some resources (a D1 database, a KV namespace...) only get their ID after
`terraform apply`, so it can't be hardcoded upfront. `cloudflare.config.ts`
reads it from an environment variable instead. To add one:

1. Add the resource in `main.tf` and an `output` for its ID in `outputs.tf`,
   e.g. `d1_database_id`.
2. Add the binding to `cloudflare.config.ts`, reading `TF_OUT_<OUTPUT NAME>`
   with an all-zero fallback:

   ```ts
   import { bindings, defineConfig } from 'cf/config';

   export default defineConfig(({ isPreview }) => ({
     worker: {
       // ...
       env: {
         DB: !isPreview && bindings.d1({
           id: process.env.TF_OUT_D1_DATABASE_ID || '00000000-0000-0000-0000-000000000000',
         }),
       },
     },
   }));
   ```

That's all — the workflow needs no changes:

- **CI**: the `terraform` job passes every non-sensitive string output to
  `deploy-worker`, which exports each as `TF_OUT_<NAME>`. This happens
  **before `pnpm build`**, and has to: the build evaluates
  `cloudflare.config.ts` and writes the result to `.cloudflare/output`, and
  `cf deploy --prebuilt` deploys from there.
- **Local dev/tests**: `astro dev` and `@cloudflare/vitest-plugin` use local
  emulation that doesn't care whether the ID is real, so the fallback works.
- **Manual remote deploy**: export the variable first, e.g.
  `export TF_OUT_D1_DATABASE_ID="$(terraform -chdir=infra output -raw d1_database_id)"`,
  then `pnpm run deploy`.

Keep the fallback. With no `id` at all, `cf deploy` auto-provisions a
resource that Terraform doesn't know about; with a zero ID it fails instead.

KV namespace IDs are 32 hex characters, so use 32 zeros there. R2 buckets are
bound by name, not ID: `bindings.r2({ name: '...', jurisdiction: 'eu' })`.

`!isPreview &&` leaves the binding out of pull request previews. That makes
`env.DB` possibly `undefined` in the generated types, which is accurate:
handle it, or give previews their own database with
`id: isPreview ? '<preview database id>' : process.env...`.

## Enabling sessions

`@astrojs/cloudflare` backs `Astro.session` with a KV namespace bound as
`SESSION`, and adds that binding to every build unless `session: false` is
set. This template sets it, so projects that don't use sessions don't need a
namespace. To turn sessions on:

1. Uncomment `cloudflare_workers_kv_namespace.session` in `main.tf` and
   `session_kv_namespace_id` in `outputs.tf`.
2. Add the binding in `cloudflare.config.ts`:

   ```ts
   SESSION: bindings.kv({
     id: isPreview
       ? '<preview namespace id>'
       : process.env.TF_OUT_SESSION_KV_NAMESPACE_ID || '00000000000000000000000000000000',
   }),
   ```

   Previews need a real, separate namespace here (add a second one in
   `main.tf`). `!isPreview &&` doesn't work for this binding: the adapter
   would add `SESSION` back without an ID, and the preview deploy would then
   auto-provision an untracked namespace.
3. Remove `session: false` from `astro.config.mjs`.

## Running locally

Set these on your **host**, before the devcontainer starts — it forwards
them in via `remoteEnv` in `.devcontainer/devcontainer.json` (which also
renames `R2_ACCESS_KEY_ID`/`R2_SECRET_ACCESS_KEY` to the `AWS_*` names
Terraform's S3-compatible backend expects; no AWS account involved, see the
comment there):

```sh
export CLOUDFLARE_API_TOKEN="..."
export CLOUDFLARE_ACCOUNT_ID="..."
export TF_STATE_BUCKET="<project>-tfstate"
export R2_ACCESS_KEY_ID="<R2 access key id>"
export R2_SECRET_ACCESS_KEY="<R2 secret access key>"
```

Rebuild/reopen the devcontainer so `remoteEnv` picks them up, then inside
the container alias the two Terraform needs as `TF_VAR_*` (add to your shell
profile so it's not a one-off):

```sh
export TF_VAR_cloudflare_api_token="$CLOUDFLARE_API_TOKEN"
export TF_VAR_cloudflare_account_id="$CLOUDFLARE_ACCOUNT_ID"
```

Then:

```sh
./infra/init.sh   # generates backend.hcl (gitignored) + terraform init
terraform -chdir=infra plan
terraform -chdir=infra apply
```

CI does the same thing (see `.github/workflows/main.yml`) using the GitHub
secrets from the setup above instead of local env vars.

**`terraform apply` cannot be run from a Claude Code cloud/remote session.**
Installing the `cloudflare/cloudflare` provider plugin needs GitHub API
access to `cloudflare/terraform-provider-cloudflare` (for release
checksums), and cloud sessions restrict GitHub API access to repos
explicitly added to that session — there's no supported way to add an
unrelated public repo to unblock it. Run `terraform apply` from CI or a
local/devcontainer session instead.
