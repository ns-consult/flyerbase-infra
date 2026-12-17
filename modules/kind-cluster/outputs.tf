# Every cluster module returns these four outputs.

output "name" {
  value = kind_cluster.this.name
}

output "endpoint" {
  value = kind_cluster.this.endpoint
}

output "cluster_ca_certificate" {
  value     = kind_cluster.this.cluster_ca_certificate
  sensitive = true
}

output "client_auth" {
  description = "Client certificate and key. Cloud modules return a token instead."
  value = {
    client_certificate = kind_cluster.this.client_certificate
    client_key         = kind_cluster.this.client_key
    token              = null
  }
  sensitive = true
}
