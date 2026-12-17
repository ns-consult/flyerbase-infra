# Local environment: kind cluster plus Argo CD.
#   tofu -chdir=envs/local init && tofu -chdir=envs/local apply

terraform {
  required_version = ">= 1.9"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "~> 0.13"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }
}

module "cluster" {
  source          = "../../modules/kind-cluster"
  name            = "flyerbase"
  kubeconfig_path = "${path.module}/kubeconfig"
}

provider "helm" {
  kubernetes = {
    host                   = module.cluster.endpoint
    cluster_ca_certificate = module.cluster.cluster_ca_certificate
    client_certificate     = module.cluster.client_auth.client_certificate
    client_key             = module.cluster.client_auth.client_key
  }
}

module "bootstrap" {
  source            = "../../modules/argocd-bootstrap"
  platform_repo_url = var.platform_repo_url

  depends_on = [module.cluster]
}

variable "platform_repo_url" {
  description = "Set once the flyerbase repo has deploy/argocd. Private repos also need Argo CD repo credentials."
  type        = string
  default     = null
}

output "kubeconfig" {
  value = "${path.module}/kubeconfig"
}
