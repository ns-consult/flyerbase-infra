output "cluster_name" {
  value = module.cluster.name
}

output "get_credentials" {
  description = "Command that writes a kubeconfig entry for the cluster."
  value       = "gcloud container clusters get-credentials ${module.cluster.name} --zone ${module.cluster.location} --project ${var.project_id}"
}

output "buckets" {
  value = module.platform.buckets
}

output "name_servers" {
  value = module.platform.name_servers
}

output "s3_key" {
  value     = module.platform.s3_key
  sensitive = true
}
