# One-time setup for a Google Cloud project, run by a human with Owner.
#
# Creates what every other root needs before it can run:
#   - the project APIs
#   - a versioned GCS bucket for OpenTofu state (the gcs backend locks natively)
#   - a Cloud KMS key for OpenTofu state encryption
#   - GitHub OIDC through Workload Identity Federation, for CI
#
# State for this root starts local. After the first apply, move it into the
# bucket it created; see README.md in this folder.

terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  apis = [
    "aiplatform.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudkms.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "dns.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
  ]
}

resource "google_project_service" "this" {
  for_each = toset(local.apis)

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_kms_key_ring" "tofu" {
  project  = var.project_id
  name     = "tofu-state"
  location = var.region

  depends_on = [google_project_service.this]
}

# OpenTofu's gcp_kms key provider wraps a fresh data key with this key on every
# write. Rotation is safe: old key versions stay enabled for decryption.
resource "google_kms_crypto_key" "tofu_state" {
  name            = "tofu-state"
  key_ring        = google_kms_key_ring.tofu.id
  purpose         = "ENCRYPT_DECRYPT"
  rotation_period = "7776000s" # 90 days

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_storage_bucket" "state" {
  project                     = var.project_id
  name                        = "${var.project_id}-tofu-state"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  # Keep 30 days of old state versions for recovery.
  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 30
    }
    action {
      type = "Delete"
    }
  }

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.this]
}

module "github_oidc" {
  source = "../modules/github-oidc"

  project_id           = var.project_id
  github_repository    = var.github_repository
  github_repository_id = var.github_repository_id
  apply_environment    = var.apply_environment
  state_bucket         = google_storage_bucket.state.name
  state_kms_key        = google_kms_crypto_key.tofu_state.id

  depends_on = [google_project_service.this]
}
