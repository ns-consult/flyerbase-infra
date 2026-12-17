# A local Kubernetes cluster in Docker, for development and CI.
# Cloud modules (EKS, GKE, AKS, Hetzner or similar) expose the same outputs
# so the bootstrap module and the envs above them do not change.

resource "kind_cluster" "this" {
  name            = var.name
  node_image      = var.node_image
  wait_for_ready  = true
  kubeconfig_path = var.kubeconfig_path

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"

      # Lets Envoy Gateway on the cluster answer on localhost:8080 and 8443.
      extra_port_mappings {
        container_port = 30080
        host_port      = 8080
      }
      extra_port_mappings {
        container_port = 30443
        host_port      = 8443
      }
    }

    dynamic "node" {
      for_each = range(var.workers)
      content {
        role = "worker"
      }
    }
  }
}
