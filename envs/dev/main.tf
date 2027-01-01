# Shared dev environment on Google Cloud: zonal GKE on Spot nodes, platform
# buckets and DNS, then Argo CD, which takes over from there.
#
#   tofu -chdir=envs/dev init -var-file=dev.tfvars
#   tofu -chdir=envs/dev plan -var-file=dev.tfvars
#
# State lives in GCS (native locking) and is encrypted by OpenTofu with a data
# key wrapped by Cloud KMS. Both come from ../../bootstrap. Backend and
# encryption settings use variables, which OpenTofu evaluates early.

terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }

  backend "gcs" {
    bucket = var.state_bucket
    prefix = "envs/dev"
  }

  encryption {
    key_provider "gcp_kms" "state" {
      kms_encryption_key = var.state_kms_key
      key_length         = 32
    }

    method "aes_gcm" "state" {
      keys = key_provider.gcp_kms.state
    }

    state {
      method   = method.aes_gcm.state
      enforced = true
    }

    plan {
      method   = method.aes_gcm.state
      enforced = true
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

module "cluster" {
  source = "../../modules/gke-cluster"

  project_id                 = var.project_id
  name                       = var.name
  region                     = var.region
  location                   = var.zone
  spot                       = true
  node_count                 = 3
  machine_type               = var.machine_type
  master_authorized_networks = var.master_authorized_networks
  deletion_protection        = false
  labels                     = { env = "dev" }
  # Code that we didn't write runs under gVisor here: the checks of the shared
  # problems desk (flyerbase ADR-0012), and the functions of hosted apps
  # (ADR-0025). One node is always up, so that somebody who calls a function
  # of an app doesn't wait minutes for a machine. Each check takes a node of its
  # own, so max is about how many run at once. The small disks keep eight nodes
  # within the region's 500 GB SSD quota. T2D has a whole core for each vCPU, for
  # a busy round of checks; e2-standard-2 is about a fifth cheaper.
  sandbox_pool = { machine_type = "t2d-standard-2", min_node_count = 1, max_node_count = 8, disk_size_gb = 30 }
}

module "platform" {
  source = "../../modules/gcp-platform"

  project_id      = var.project_id
  name            = var.name
  bucket_location = var.region
  workload_pool   = module.cluster.workload_pool
  dns_domain      = var.dns_domain == "" ? null : var.dns_domain
  force_destroy   = true
  labels          = { env = "dev" }

  # The model gateway in flyerbase-system, plus the hosted flyer demo's own
  # gateway (demo.flyer-base.com runs its agents on Gemini).
  vertex_users = ["flyerbase-system/modelgw", "fb-demo-dev/modelgw", "flyerbase-cloud/flyerbase-cloud"]
}

provider "helm" {
  kubernetes = {
    host                   = module.cluster.endpoint
    cluster_ca_certificate = module.cluster.cluster_ca_certificate
    token                  = module.cluster.client_auth.token
  }
}

module "bootstrap" {
  source = "../../modules/argocd-bootstrap"

  platform_repo_url   = var.platform_repo_url
  cluster_labels      = { "flyerbase.dev/env" = "dev" }
  cluster_annotations = module.platform.cluster_annotations

  depends_on = [module.cluster]
}
