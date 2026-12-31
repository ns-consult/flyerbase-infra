variable "project_id" {
  description = "Google Cloud project that holds the cluster."
  type        = string
}

variable "name" {
  description = "Cluster name. Also prefixes the network, subnet, router and node service account."
  type        = string
  default     = "flyerbase"
}

variable "region" {
  description = "Region for the network, subnet and Cloud NAT."
  type        = string
}

variable "location" {
  description = <<-EOT
    Where the control plane lives. A zone (us-central1-a) gives a zonal cluster: one control
    plane, covered by the GKE free tier for one cluster per billing account, which suits dev.
    A region (us-central1) gives a regional cluster with three control plane replicas and
    node_count nodes in each zone, which suits production.
  EOT
  type        = string
}

variable "node_locations" {
  description = "Zones for nodes. Empty uses the location's default (the zone itself, or three zones of the region)."
  type        = list(string)
  default     = []
}

variable "release_channel" {
  description = "GKE release channel: RAPID, REGULAR or STABLE."
  type        = string
  default     = "REGULAR"
}

variable "subnet_cidr" {
  type    = string
  default = "10.10.0.0/20"
}

variable "pods_cidr" {
  type    = string
  default = "10.20.0.0/14"
}

variable "services_cidr" {
  type    = string
  default = "10.30.0.0/20"
}

variable "master_ipv4_cidr" {
  description = "A /28 for the control plane's private endpoint. Must not overlap the ranges above."
  type        = string
  default     = "172.16.0.0/28"
}

variable "master_authorized_networks" {
  description = "CIDRs allowed to reach the public control plane endpoint. Empty allows any address, which is fine with IAM auth but not ideal."
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  default = []
}

variable "machine_type" {
  description = "Node machine type. e2-standard-4 (4 vCPU, 16 GB) leaves room for JetStream, Postgres, Knative and Argo CD on three nodes."
  type        = string
  default     = "e2-standard-4"
}

variable "spot" {
  description = "Use Spot VMs for nodes. Roughly 60 to 90 percent cheaper; GKE can reclaim them at any time, so keep it for dev."
  type        = bool
  default     = true
}

variable "node_count" {
  description = "Minimum nodes per node zone. Three in one zone gives JetStream and Postgres real replicas."
  type        = number
  default     = 3

  validation {
    condition     = var.node_count >= 1
    error_message = "node_count must be at least 1."
  }
}

variable "max_node_count" {
  description = "Autoscaler ceiling per node zone."
  type        = number
  default     = 6
}

variable "disk_size_gb" {
  type    = number
  default = 50
}

variable "disk_type" {
  type    = string
  default = "pd-balanced"
}

variable "deletion_protection" {
  description = "Block tofu destroy of the cluster. Turn off for throwaway dev clusters."
  type        = bool
  default     = true
}

variable "managed_prometheus" {
  description = "Collect Prometheus metrics in the cluster and keep them in Cloud Monitoring, which bills each sample. Off, bring a Prometheus of your own."
  type        = bool
  default     = false
}

variable "monitoring_components" {
  description = "What GKE itself reports to Cloud Monitoring. The Kubernetes state ones, such as POD and DEPLOYMENT, need managed_prometheus."
  type        = list(string)
  default     = ["SYSTEM_COMPONENTS"]

  validation {
    condition     = contains(var.monitoring_components, "SYSTEM_COMPONENTS")
    error_message = "monitoring_components needs SYSTEM_COMPONENTS."
  }

  validation {
    condition     = var.managed_prometheus || length(var.monitoring_components) == 1
    error_message = "monitoring_components beyond SYSTEM_COMPONENTS need managed_prometheus."
  }
}

variable "labels" {
  description = "Labels applied to the cluster and nodes."
  type        = map(string)
  default     = {}
}

variable "sandbox_pool" {
  description = <<-EOT
    A GKE Sandbox (gVisor) node pool for the pods that run agent-written code
    (flyerbase ADR-0012). GKE then serves RuntimeClass gvisor and schedules
    those pods only here. null means no pool. GKE Sandbox needs its own pool:
    the default pool cannot run gVisor, and system pods cannot run on this one.
  EOT
  type = object({
    machine_type   = optional(string, "e2-standard-2")
    min_node_count = optional(number, 1)
    max_node_count = optional(number, 3)
    disk_size_gb   = optional(number) # the cluster's disk_size_gb if null
  })
  default = null

  validation {
    condition     = var.sandbox_pool == null || try(var.sandbox_pool.min_node_count >= 0 && var.sandbox_pool.max_node_count >= max(1, var.sandbox_pool.min_node_count), false)
    error_message = "sandbox_pool: min_node_count >= 0 and max_node_count >= max(1, min_node_count)."
  }
}
