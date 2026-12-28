# Empty on purpose — no resources are provisioned yet (see main.tf).
#
# Add an output here when cloudflare.config.ts needs a resource's generated
# ID. CI exposes every non-sensitive string output to the build as
# TF_OUT_<NAME> (uppercased), so no workflow change is needed — see README.md
# "Wiring a Terraform-provisioned ID into cloudflare.config.ts". Don't output
# the account ID or any other value that is also a GitHub secret: GitHub drops
# job outputs that contain one.
#
# output "d1_database_id" {
#   value = cloudflare_d1_database.example.id
# }
#
# output "session_kv_namespace_id" {
#   value = cloudflare_workers_kv_namespace.session.id
# }
