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

output "settings" {
  description = "How the cluster is made, for the tests of an env."
  value = {
    zones               = google_container_cluster.this.node_locations
    min_nodes           = google_container_node_pool.default.autoscaling[0].min_node_count * max(1, length(var.node_locations))
    spot                = google_container_node_pool.default.node_config[0].spot
    deletion_protection = google_container_cluster.this.deletion_protection
    managed_prometheus  = google_container_cluster.this.monitoring_config[0].managed_prometheus[0].enabled
    logging             = google_container_cluster.this.logging_config[0].enable_components
  }
}
