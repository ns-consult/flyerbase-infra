# Google Cloud resources the platform needs outside the cluster:
# buckets, a DNS zone, and IAM for Kubernetes service accounts.
#
# IAM goes straight to Kubernetes service accounts through Workload Identity
# Federation for GKE principals, so there are no Google service accounts to
# impersonate and no keys, with one exception. Flyerbase's Storage API, hosting
# and log archive use the S3 API on every store, which Cloud Storage takes only
# with an HMAC key. One key can use those buckets and nothing else.

data "google_project" "this" {
  project_id = var.project_id
}

locals {
  labels = merge({ app = "flyerbase", managed-by = "opentofu" }, var.labels)

  # principal://iam.googleapis.com/projects/NUMBER/locations/global/workloadIdentityPools/POOL/subject/ns/NS/sa/KSA
  principal_prefix = "principal://iam.googleapis.com/projects/${data.google_project.this.number}/locations/global/workloadIdentityPools/${var.workload_pool}/subject"

  ksa_principal = { for ksa in distinct(flatten([
    for b in var.buckets : concat(b.writers, b.readers)
  ])) : ksa => "${local.principal_prefix}/ns/${split("/", ksa)[0]}/sa/${split("/", ksa)[1]}" }

  bucket_bindings = merge([
    for key, b in var.buckets : merge(
      { for ksa in b.writers : "${key}|${ksa}|writer" => { bucket = key, ksa = ksa, role = "roles/storage.objectUser" } },
      { for ksa in b.readers : "${key}|${ksa}|reader" => { bucket = key, ksa = ksa, role = "roles/storage.objectViewer" } },
    )
  ]...)
}

resource "google_storage_bucket" "this" {
  for_each = var.buckets

  project                     = var.project_id
  name                        = "${var.name}-${each.key}-${var.project_id}"
  location                    = coalesce(each.value.location, var.bucket_location)
  storage_class               = each.value.storage_class
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.force_destroy
  labels                      = local.labels

  versioning {
    enabled = each.value.versioning
  }

  # Without one the bucket has Google's default, seven days.
  dynamic "soft_delete_policy" {
    for_each = each.value.soft_delete_days == null ? [] : [each.value.soft_delete_days]
    content {
      retention_duration_seconds = soft_delete_policy.value * 86400
    }
  }

  # Nobody can delete an object for good before it is this old. Locked, not even
  # the owner of the project can shorten or remove the rule, ever.
  dynamic "retention_policy" {
    for_each = each.value.retention_days == null ? [] : [each.value.retention_days]
    content {
      retention_period = retention_policy.value * 86400
      is_locked        = each.value.retention_locked
    }
  }

  dynamic "lifecycle_rule" {
    for_each = each.value.coldline_after == null ? [] : [each.value.coldline_after]
    content {
      condition {
        age = lifecycle_rule.value
      }
      action {
        type          = "SetStorageClass"
        storage_class = "COLDLINE"
      }
    }
  }

  dynamic "lifecycle_rule" {
    for_each = each.value.delete_after == null ? [] : [each.value.delete_after]
    content {
      condition {
        age = lifecycle_rule.value
      }
      action {
        type = "Delete"
      }
    }
  }

  # Keep old versions from piling up in versioned buckets.
  dynamic "lifecycle_rule" {
    for_each = each.value.versioning ? [1] : []
    content {
      condition {
        days_since_noncurrent_time = each.value.noncurrent_days
      }
      action {
        type = "Delete"
      }
    }
  }
}

resource "google_storage_bucket_iam_member" "ksa" {
  for_each = local.bucket_bindings

  bucket = google_storage_bucket.this[each.value.bucket].name
  role   = each.value.role
  member = local.ksa_principal[each.value.ksa]
}

locals {
  s3_buckets = { for key, b in var.buckets : key => b if b.s3 }
}

resource "google_service_account" "s3" {
  count = length(local.s3_buckets) > 0 ? 1 : 0

  project      = var.project_id
  account_id   = "${var.name}-s3"
  display_name = "S3 API access to Flyerbase's buckets"
}

resource "google_storage_bucket_iam_member" "s3" {
  for_each = local.s3_buckets

  bucket = google_storage_bucket.this[each.key].name
  role   = "roles/storage.objectUser"
  member = "serviceAccount:${google_service_account.s3[0].email}"
}

resource "google_storage_hmac_key" "s3" {
  count = length(local.s3_buckets) > 0 ? 1 : 0

  project               = var.project_id
  service_account_email = google_service_account.s3[0].email
}

resource "google_dns_managed_zone" "this" {
  count = var.dns_domain == null ? 0 : 1

  project     = var.project_id
  name        = replace(trimsuffix(var.dns_domain, "."), ".", "-")
  dns_name    = "${trimsuffix(var.dns_domain, ".")}."
  description = "Flyerbase records managed by ExternalDNS and cert-manager"
  labels      = local.labels

  dnssec_config {
    state = "on"
  }
}

# Zone-scoped roles/dns.admin is enough for ExternalDNS and for cert-manager's
# DNS-01 solver, which only touch records in this zone.
resource "google_dns_managed_zone_iam_member" "ksa" {
  for_each = var.dns_domain == null ? toset([]) : toset(var.dns_admins)

  project      = var.project_id
  managed_zone = google_dns_managed_zone.this[0].name
  role         = "roles/dns.admin"
  member       = "${local.principal_prefix}/ns/${split("/", each.value)[0]}/sa/${split("/", each.value)[1]}"
}

# The model gateway is the only egress to model providers. On Google Cloud
# it calls Gemini on Vertex AI as its own Kubernetes service account.
resource "google_project_iam_member" "vertex" {
  for_each = toset(var.vertex_users)

  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = "${local.principal_prefix}/ns/${split("/", each.value)[0]}/sa/${split("/", each.value)[1]}"
}

# What else a workload may do in the project, as its own Kubernetes service account.
resource "google_project_iam_member" "workload" {
  for_each = merge([
    for ksa, roles in var.workload_roles : { for role in roles : "${ksa}|${role}" => { ksa = ksa, role = role } }
  ]...)

  project = var.project_id
  role    = each.value.role
  member  = "${local.principal_prefix}/ns/${split("/", each.value.ksa)[0]}/sa/${split("/", each.value.ksa)[1]}"
}
