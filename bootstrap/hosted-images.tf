# The dashboard of the hosted Flyerbase (ns-consult/flyerbase-cloud, private).
#
# It has an Artifact Registry repository and a service account of its own, so
# that repo's workflows can't replace an image of the platform, nor the other
# way round.

resource "google_artifact_registry_repository" "hosted" {
  project       = var.project_id
  location      = var.region
  repository_id = "flyerbase-cloud"
  format        = "DOCKER"
  description   = "The dashboard of the hosted Flyerbase, built with Cloud Native Buildpacks."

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

resource "google_iam_workload_identity_pool_provider" "hosted_images" {
  project                            = var.project_id
  workload_identity_pool_id          = module.github_oidc.pool_id
  workload_identity_pool_provider_id = "flyerbase-cloud-images"
  display_name                       = "flyerbase-cloud image builds"

  attribute_condition = "${var.hosted_repository_id == null ? "assertion.repository == '${var.hosted_repository}'" : "assertion.repository_id == '${var.hosted_repository_id}'"} && assertion.ref == 'refs/heads/main'"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "hosted_image_push" {
  project      = var.project_id
  account_id   = "hosted-image-push"
  display_name = "Pushes flyerbase-cloud images from GitHub Actions"
}

resource "google_service_account_iam_member" "hosted_image_push" {
  service_account_id = google_service_account.hosted_image_push.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${module.github_oidc.pool_name}/attribute.repository/${var.hosted_repository}"
}

resource "google_artifact_registry_repository_iam_member" "hosted_image_push" {
  project    = var.project_id
  location   = google_artifact_registry_repository.hosted.location
  repository = google_artifact_registry_repository.hosted.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.hosted_image_push.member
}
