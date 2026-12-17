# The same four outputs as kind-cluster, plus GKE specifics.

data "google_client_config" "current" {}

output "name" {
  value = google_container_cluster.this.name
}

output "endpoint" {
  value = "https://${google_container_cluster.this.endpoint}"
}

output "cluster_ca_certificate" {
  value     = base64decode(google_container_cluster.this.master_auth[0].cluster_ca_certificate)
  sensitive = true
}

output "client_auth" {
  description = "A short-lived OAuth token for whoever runs tofu. GKE has no client certificates here."
  value = {
    client_certificate = null
    client_key         = null
    token              = data.google_client_config.current.access_token
  }
  sensitive = true
}

output "location" {
  value = google_container_cluster.this.location
}

output "workload_pool" {
  description = "Workload Identity pool, PROJECT.svc.id.goog. Used to grant IAM to Kubernetes service accounts."
  value       = google_container_cluster.this.workload_identity_config[0].workload_pool
}

output "network" {
  value = google_compute_network.this.id
}
