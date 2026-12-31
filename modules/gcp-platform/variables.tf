variable "project_id" {
  type = string
}

variable "name" {
  description = "Prefix for bucket names. Bucket names are global, so the project id is appended too."
  type        = string
  default     = "flyerbase"
}

variable "bucket_location" {
  description = "Bucket location: a region (cheapest, matches the cluster) or a multi-region such as US."
  type        = string
}

variable "workload_pool" {
  description = "The cluster's Workload Identity pool, PROJECT.svc.id.goog, from the cluster module."
  type        = string
}

variable "buckets" {
  description = <<-EOT
    Buckets to create, keyed by purpose. Each lists the Kubernetes service accounts
    (namespace/name) that get object access through Workload Identity, and an optional
    lifecycle rule that moves objects to a colder storage class after some days.
    s3 opens the bucket to clients that speak the S3 API: one service account with an
    HMAC key (output s3_key) can use all buckets with s3 and nothing else.


    location puts a bucket elsewhere than bucket_location, such as in a second region.
    noncurrent_days is how long a versioned bucket keeps what was replaced or deleted.
    soft_delete_days is how long Google keeps what is deleted for good: 0, or 7 to 90,
    and 7 if null. retention_days protects each object until it is that old. It needs
    versioning: without it, writing an object again would fail, and Barman writes each
    backup's backup.info twice. retention_locked can never be undone.
  EOT
  type = map(object({
    storage_class  = optional(string, "STANDARD")
    versioning     = optional(bool, false)
    writers        = optional(list(string), [])
    readers        = optional(list(string), [])
    coldline_after = optional(number)
    delete_after   = optional(number)
    s3             = optional(bool, false)


    location         = optional(string)
    noncurrent_days  = optional(number, 30)
    soft_delete_days = optional(number)
    retention_days   = optional(number)
    retention_locked = optional(bool, false)
  }))
  default = {
    # The cold tier of the event log: JetStream streams archived as Parquet / Iceberg.
    events-archive = {
      s3             = true
      coldline_after = 90
    }
    # User files behind the Flyerbase Storage API, and hosted sites.
    storage = {
      versioning = true
      s3         = true
    }
  }

  validation {
    condition     = alltrue([for b in var.buckets : b.retention_days == null || b.versioning])
    error_message = "buckets: retention_days needs versioning, or objects can't be written again."
  }

  validation {
    condition     = alltrue([for b in var.buckets : !b.retention_locked || b.retention_days != null])
    error_message = "buckets: retention_locked needs retention_days."
  }

  validation {
    condition     = alltrue([for b in var.buckets : b.soft_delete_days == null || b.soft_delete_days == 0 || try(b.soft_delete_days >= 7 && b.soft_delete_days <= 90, false)])
    error_message = "buckets: soft_delete_days is 0, or 7 to 90."
  }
}

variable "force_destroy" {
  description = "Let tofu destroy non-empty buckets. Only for throwaway environments."
  type        = bool
  default     = false
}

variable "dns_domain" {
  description = "Domain for a Cloud DNS public zone, such as dev.flyerbase.example. Null skips DNS. Delegate it by adding the name_servers output as NS records at the parent."
  type        = string
  default     = null
}

variable "dns_admins" {
  description = "Kubernetes service accounts (namespace/name) that manage records in the zone through Workload Identity."
  type        = list(string)
  default = [
    "external-dns/external-dns",
    "cert-manager/cert-manager",
  ]
}

variable "vertex_users" {
  description = "Kubernetes service accounts (namespace/name) that may call Vertex AI models through Workload Identity: the model gateway."
  type        = list(string)
  default     = ["flyerbase-system/modelgw"]
}

variable "workload_roles" {
  description = "Roles on the project for Kubernetes service accounts, by namespace/name: for a function that calls Google's APIs (flyerbase docs/functions.md, \"A cloud identity\"). For a bucket use its writers and readers instead."
  type        = map(list(string))
  default     = {}

  validation {
    condition     = alltrue([for ksa in keys(var.workload_roles) : length(regexall("^[a-z0-9-]+/[a-z0-9.-]+$", ksa)) == 1])
    error_message = "Name each service account as namespace/name."
  }

  validation {
    condition     = length(setintersection(flatten(values(var.workload_roles)), ["roles/owner", "roles/editor"])) == 0
    error_message = "Give a workload the roles that it needs, not roles/owner or roles/editor."
  }
}

variable "labels" {
  type    = map(string)
  default = {}
}
