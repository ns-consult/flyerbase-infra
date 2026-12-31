# An example of a production environment on Google Cloud, to copy: a regional
# cluster on on-demand nodes in three zones, buckets that outlive a lost region
# and a wrong command, and metrics and logs on. README.md says what to set, what
# it costs while idle, and what is still yours to do.
#
#   tofu -chdir=envs/production init -var-file=production.tfvars
#   tofu -chdir=envs/production plan -var-file=production.tfvars
#
# State lives in GCS and is encrypted, as in envs/dev. Run ../../bootstrap in this
# project first. CI only tests this folder; it plans and applies envs/dev.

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
    prefix = "envs/production"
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

  project_id = var.project_id
  name       = var.name
  region     = var.region

  # A region in place of a zone: three copies of the control plane, and node_count
  # nodes in each zone.
  location       = var.region
  node_locations = var.zones
  spot           = false
  node_count     = var.nodes_per_zone
  max_node_count = var.max_nodes_per_zone
  machine_type   = var.machine_type
  sandbox_pool   = var.sandbox_pool

  master_authorized_networks = var.master_authorized_networks
  deletion_protection        = true

  managed_prometheus    = true
  monitoring_components = ["SYSTEM_COMPONENTS", "STORAGE", "POD", "DEPLOYMENT", "STATEFULSET", "DAEMONSET", "HPA"]

  labels = { env = "production" }
}

module "platform" {
  source = "../../modules/gcp-platform"

  project_id      = var.project_id
  name            = var.name
  bucket_location = var.region
  workload_pool   = module.cluster.workload_pool
  dns_domain      = var.dns_domain
  force_destroy   = false
  labels          = { env = "production" }

  # Flyerbase promises that an erased person is gone everywhere after 30 days
  # (docs/erasure.md in the flyerbase repo). So no bucket keeps an old version for
  # more than 7 days, and the versions take the place of Google's soft delete:
  # both together would add up.
  buckets = {
    # Postgres' base backups and WAL. Barman deletes them after 21 days
    # (postgres.backup.retentionDays), and 7 days later they are gone.
    backups = {
      location         = var.backup_region
      versioning       = true
      noncurrent_days  = 7
      soft_delete_days = 0
      retention_days   = var.backup_retention_days
      retention_locked = var.lock_backups
      writers          = var.postgres_service_accounts
    }
    # The event log's archive, from which a lost cluster is built again. It has no
    # retention: an erasure must be able to take a person out of it.
    events-archive = {
      location         = var.backup_region
      versioning       = true
      noncurrent_days  = 7
      soft_delete_days = 0
    }
    # Users' files.
    storage = {
      location         = var.files_location
      versioning       = true
      noncurrent_days  = 7
      soft_delete_days = 0
    }
  }

  vertex_users = var.vertex_users
}

provider "helm" {
  kubernetes = {
    host                   = module.cluster.endpoint
    cluster_ca_certificate = module.cluster.cluster_ca_certificate
    token                  = module.cluster.client_auth.token
  }
}

# Argo CD, with a repository of your own. deploy/argocd in the flyerbase repo is
# what the maintainers' own cluster runs, with their demo and their website.
module "bootstrap" {
  source = "../../modules/argocd-bootstrap"

  platform_repo_url      = var.platform_repo_url
  platform_repo_revision = var.platform_repo_revision
  platform_repo_path     = var.platform_repo_path
  cluster_labels         = { "flyerbase.dev/env" = "production" }
  cluster_annotations    = module.platform.cluster_annotations

  depends_on = [module.cluster]
}
