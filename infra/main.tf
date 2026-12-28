# Empty on purpose — this is a skeleton, not working resources yet.
#
# Add Cloudflare resources here as the project needs them, e.g. a D1
# database or Zero Trust Access apps/policies:
#
# resource "cloudflare_d1_database" "example" {
#   account_id   = var.cloudflare_account_id
#   name         = "example"
#
#   # Restricts where this database's data is stored/processed. Defaults to
#   # EU for this template — see "Storage defaults to EU" in README.md.
#   # Takes precedence over primary_location_hint below if both are set.
#   jurisdiction = var.storage_jurisdiction
#
#   # Cloudflare's API always returns this as an object (never null) once
#   # the database exists. Left undeclared, Terraform's plan tries to
#   # "correct" it to null on every apply, and the API rejects that PUT
#   # with 400 Invalid property: read_replication => Expected object,
#   # received null. Pin it to the API's own default so there's no drift.
#   read_replication = {
#     mode = "disabled"
#   }
# }
#
# If cloudflare.config.ts needs a resource's generated ID (like a D1
# database ID), add an output for it in outputs.tf — see the commented
# example there and README.md "Wiring a Terraform-provisioned ID into
# cloudflare.config.ts".
#
# resource "cloudflare_r2_bucket" "example" {
#   account_id   = var.cloudflare_account_id
#   name         = "example"
#
#   # "location" is only a best-effort initial-placement hint; "jurisdiction"
#   # is the actual data-residency guarantee. Both default to EU for this
#   # template — see "Storage defaults to EU" in README.md.
#   location     = "weur"
#   jurisdiction = var.storage_jurisdiction
# }
#
# KV namespace for Astro sessions. Only needed once a project turns sessions
# on (they're off in astro.config.mjs) — see README.md "Enabling sessions".
#
# resource "cloudflare_workers_kv_namespace" "session" {
#   account_id   = var.cloudflare_account_id
#   title        = "<project>-session"
#   jurisdiction = var.storage_jurisdiction # can only be set at creation
# }
#
# resource "cloudflare_zero_trust_access_policy" "example" {
#   account_id = var.cloudflare_account_id
#   name       = "example-policy"
#   decision   = "allow"
#   include    = [{ email_domain = { domain = "your-domain.com" } }]
# }
#
# resource "cloudflare_zero_trust_access_application" "example" {
#   account_id = var.cloudflare_account_id
#   name       = "example"
#   domain     = "example.<your-domain>.com"
#   type       = "self_hosted"
#   policies   = [{ id = cloudflare_zero_trust_access_policy.example.id, precedence = 1 }]
# }
