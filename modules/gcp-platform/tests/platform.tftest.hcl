# Runs offline: tofu -chdir=modules/gcp-platform test
mock_provider "google" {
  mock_data "google_project" {
    defaults = {
      number = "123456789"
    }
  }
}

variables {
  project_id      = "demo"
  bucket_location = "us-central1"
  workload_pool   = "demo.svc.id.goog"
}

run "defaults" {
  command = plan

  assert {
    condition     = google_storage_bucket.this["storage"].name == "flyerbase-storage-demo"
    error_message = "bucket name should be name-purpose-project"
  }

  assert {
    condition     = length(google_storage_hmac_key.s3) == 1 && length(google_storage_bucket_iam_member.s3) == 2 && google_storage_bucket_iam_member.s3["storage"].bucket == "flyerbase-storage-demo" && google_storage_bucket_iam_member.s3["storage"].role == "roles/storage.objectUser"
    error_message = "one S3 key can use both buckets"
  }

  assert {
    condition     = length(google_storage_bucket_iam_member.ksa) == 0
    error_message = "no Kubernetes service account needs these buckets"
  }

  assert {
    condition     = google_project_iam_member.vertex["flyerbase-system/modelgw"].role == "roles/aiplatform.user" && google_project_iam_member.vertex["flyerbase-system/modelgw"].member == "principal://iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/demo.svc.id.goog/subject/ns/flyerbase-system/sa/modelgw"
    error_message = "the model gateway KSA calls Vertex AI"
  }

  assert {
    condition     = length(google_dns_managed_zone.this) == 0 && length(google_dns_managed_zone_iam_member.ksa) == 0
    error_message = "no DNS without dns_domain"
  }
}

run "native_clients" {
  command = plan

  variables {
    buckets = {
      storage        = { writers = ["flyerbase-system/storage-api"] }
      events-archive = { readers = ["flyerbase-system/projection-rebuilder"] }
    }
  }

  assert {
    condition     = length(google_storage_hmac_key.s3) == 0 && length(google_service_account.s3) == 0
    error_message = "no key unless a bucket asks for one"
  }

  assert {
    condition     = google_storage_bucket_iam_member.ksa["storage|flyerbase-system/storage-api|writer"].member == "principal://iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/demo.svc.id.goog/subject/ns/flyerbase-system/sa/storage-api"
    error_message = "writer binding should target the KSA principal"
  }

  assert {
    condition     = google_storage_bucket_iam_member.ksa["events-archive|flyerbase-system/projection-rebuilder|reader"].role == "roles/storage.objectViewer"
    error_message = "readers get objectViewer"
  }
}

run "with_dns" {
  command = plan

  variables {
    dns_domain = "dev.flyerbase.example."
  }

  assert {
    condition     = google_dns_managed_zone.this[0].dns_name == "dev.flyerbase.example." && google_dns_managed_zone.this[0].name == "dev-flyerbase-example"
    error_message = "zone name and dns_name"
  }

  assert {
    condition     = length(google_dns_managed_zone_iam_member.ksa) == 2
    error_message = "external-dns and cert-manager both get zone access"
  }
}

run "workload_roles" {
  command = plan

  variables {
    workload_roles = { "fb-demo-dev/exporter" = ["roles/bigquery.jobUser", "roles/datastore.user"] }
  }

  assert {
    condition     = length(google_project_iam_member.workload) == 2 && google_project_iam_member.workload["fb-demo-dev/exporter|roles/datastore.user"].member == "principal://iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/demo.svc.id.goog/subject/ns/fb-demo-dev/sa/exporter"
    error_message = "each role goes to the function's own KSA principal"
  }
}

run "no_owner_for_a_workload" {
  command = plan

  variables {
    workload_roles = { "fb-demo-dev/exporter" = ["roles/owner"] }
  }

  expect_failures = [var.workload_roles]
}

run "buckets_stay_as_they_were" {
  command = plan

  assert {
    condition     = alltrue([for b in google_storage_bucket.this : upper(b.location) == "US-CENTRAL1" && length(b.retention_policy) == 0])
    error_message = "without its own settings a bucket is in bucket_location and has no retention"
  }

  assert {
    condition     = [for r in google_storage_bucket.this["storage"].lifecycle_rule : one(r.condition).days_since_noncurrent_time if one(r.action).type == "Delete"] == [30]
    error_message = "old versions stay 30 days unless told otherwise"
  }
}

run "a_protected_bucket_elsewhere" {
  command = plan

  variables {
    buckets = {
      backups = { versioning = true, location = "us-east1", noncurrent_days = 7, soft_delete_days = 0, retention_days = 14, retention_locked = true }
      files   = {}
    }
  }

  assert {
    condition     = upper(google_storage_bucket.this["backups"].location) == "US-EAST1" && upper(google_storage_bucket.this["files"].location) == "US-CENTRAL1"
    error_message = "one bucket is in the second region"
  }

  assert {
    condition     = tonumber(google_storage_bucket.this["backups"].retention_policy[0].retention_period) == 1209600 && google_storage_bucket.this["backups"].retention_policy[0].is_locked
    error_message = "14 days, locked"
  }

  assert {
    condition     = google_storage_bucket.this["backups"].soft_delete_policy[0].retention_duration_seconds == 0
    error_message = "no soft delete beside the versions"
  }
}

run "retention_needs_versions" {
  command = plan

  variables {
    buckets = { backups = { retention_days = 14 } }
  }

  expect_failures = [var.buckets]
}

run "a_lock_needs_a_time" {
  command = plan

  variables {
    buckets = { backups = { versioning = true, retention_locked = true } }
  }

  expect_failures = [var.buckets]
}

run "soft_delete_has_limits" {
  command = plan

  variables {
    buckets = { backups = { soft_delete_days = 3 } }
  }

  expect_failures = [var.buckets]
}
