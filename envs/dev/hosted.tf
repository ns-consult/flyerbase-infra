# Hosted Flyerbase: people's apps are at {id}.built.flyer-base.com, all behind one
# wildcard record and one wildcard certificate (deploy/hosted in flyerbase). The
# domain's own DNS is elsewhere and delegates this name here with NS records, so
# that cert-manager can prove to Let's Encrypt that the name is ours.

locals {
  apps_domain = "built.flyer-base.com"
}

resource "google_dns_managed_zone" "apps" {
  project     = var.project_id
  name        = replace(local.apps_domain, ".", "-")
  dns_name    = "${local.apps_domain}."
  description = "Apps of the hosted Flyerbase"
  labels      = { app = "flyerbase", env = "dev", managed-by = "opentofu" }
}

# The gateway of all public sites (Service kourier in kourier-system). The name
# itself is the dashboard's, and the apps are below it.
resource "google_dns_record_set" "apps" {
  for_each = toset(["", "*."])

  project      = var.project_id
  managed_zone = google_dns_managed_zone.apps.name
  name         = "${each.value}${google_dns_managed_zone.apps.dns_name}"
  type         = "A"
  ttl          = 300
  rrdatas      = [var.gateway_address]
}

data "google_project" "this" {
  project_id = var.project_id
}

# For the certificate's DNS-01 challenge, and in this zone only.
resource "google_dns_managed_zone_iam_member" "cert_manager" {
  project      = var.project_id
  managed_zone = google_dns_managed_zone.apps.name
  role         = "roles/dns.admin"
  member       = "principal://iam.googleapis.com/projects/${data.google_project.this.number}/locations/global/workloadIdentityPools/${module.cluster.workload_pool}/subject/ns/cert-manager/sa/cert-manager"
}

output "apps_name_servers" {
  description = "Add these as NS records for \"built\" where the domain's DNS is."
  value       = google_dns_managed_zone.apps.name_servers
}

moved {
  from = google_dns_record_set.apps
  to   = google_dns_record_set.apps["*."]
}
