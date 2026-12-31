output "buckets" {
  description = "Bucket names keyed by purpose."
  value       = { for k, b in google_storage_bucket.this : k => b.name }
}

output "dns_zone" {
  value = var.dns_domain == null ? null : google_dns_managed_zone.this[0].name
}

output "name_servers" {
  description = "Add these as NS records for dns_domain at the parent zone to delegate it."
  value       = var.dns_domain == null ? [] : google_dns_managed_zone.this[0].name_servers
}

output "cluster_annotations" {
  description = <<-EOT
    Facts the platform charts need, flattened for an Argo CD cluster secret's annotations.
    ApplicationSets read them with the cluster generator, for example
    {{ index .metadata.annotations "flyerbase.dev/bucket-storage" }}.
  EOT
  value = merge(
    {
      "flyerbase.dev/cloud"      = "gcp"
      "flyerbase.dev/project-id" = var.project_id
    },
    { for k, b in google_storage_bucket.this : "flyerbase.dev/bucket-${k}" => b.name },
    var.dns_domain == null ? {} : {
      "flyerbase.dev/dns-domain" = trimsuffix(var.dns_domain, ".")
      "flyerbase.dev/dns-zone"   = google_dns_managed_zone.this[0].name
    },
  )
}

output "s3_key" {
  description = "HMAC key for the buckets with s3, for the Secret that Flyerbase's chart reads (README)."
  sensitive   = true
  value = length(google_storage_hmac_key.s3) == 0 ? null : {
    S3_ACCESS_KEY_ID     = google_storage_hmac_key.s3[0].access_id
    S3_SECRET_ACCESS_KEY = google_storage_hmac_key.s3[0].secret
  }
}

output "bucket_settings" {
  description = "How each bucket keeps its objects, for the tests of an env."
  value = { for k, b in google_storage_bucket.this : k => {
    location         = upper(b.location)
    versioning       = b.versioning[0].enabled
    force_destroy    = b.force_destroy
    noncurrent_days  = var.buckets[k].versioning ? var.buckets[k].noncurrent_days : 0
    soft_delete_days = coalesce(var.buckets[k].soft_delete_days, 7)
    retention_days   = var.buckets[k].retention_days
    retention_locked = try(b.retention_policy[0].is_locked, false)
  } }
}
