# Container images for the platform and its websites.
#
# One Docker repository in Artifact Registry, in the cluster's region. GKE nodes
# already read from it (roles/artifactregistry.reader on the node service account,
# see modules/gke-cluster). The flyerbase repo's workflows push to it through a
# second provider in the GitHub pool, limited to that repo's main branch, so pull
# requests from forks can never publish an image. No keys anywhere.

resource "google_artifact_registry_repository" "images" {
  project       = var.project_id
  location      = var.region
  repository_id = "flyerbase"
  format        = "DOCKER"
  description   = "Flyerbase platform and website images, built with Cloud Native Buildpacks."

  # Keep the ten newest images per package and anything tagged; drop the rest
  # after 30 days.
  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 10
    }
  }

  cleanup_policies {
    id     = "delete-old"
    action = "DELETE"
    condition {
      tag_state  = "UNTAGGED"
      older_than = "2592000s"
    }
  }

  depends_on = [google_project_service.this]
}

locals {
  image_repo_condition = var.image_repository_id == null ? "assertion.repository == '${var.image_repository}'" : "assertion.repository_id == '${var.image_repository_id}'"
}

resource "google_iam_workload_identity_pool_provider" "images" {
  project                            = var.project_id
  workload_identity_pool_id          = module.github_oidc.pool_id
  workload_identity_pool_provider_id = "flyerbase-images"
  display_name                       = "flyerbase image builds"

  attribute_condition = "${local.image_repo_condition} && assertion.ref == 'refs/heads/main'"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "image_push" {
  project      = var.project_id
  account_id   = "image-push"
  display_name = "Pushes flyerbase images from GitHub Actions"
}

resource "google_service_account_iam_member" "image_push" {
  service_account_id = google_service_account.image_push.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${module.github_oidc.pool_name}/attribute.repository/${var.image_repository}"
}

resource "google_artifact_registry_repository_iam_member" "image_push" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.image_push.member
}

# Sigstore policy-controller in the cluster (flyerbase deploy/argocd/image-policy.yaml)
# reads image signatures from this repository as its Kubernetes service account,
# through Workload Identity Federation for GKE. Read-only.
data "google_project" "this" {
  project_id = var.project_id
}

resource "google_artifact_registry_repository_iam_member" "image_policy" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.reader"
  member     = "principal://iam.googleapis.com/projects/${data.google_project.this.number}/locations/global/workloadIdentityPools/${var.project_id}.svc.id.goog/subject/ns/cosign-system/sa/image-policy-policy-controller-webhook"
}
