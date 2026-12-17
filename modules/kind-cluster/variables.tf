variable "name" {
  description = "Cluster name."
  type        = string
  default     = "flyerbase"
}

variable "node_image" {
  description = "kindest/node image. Pin it so every developer gets the same Kubernetes version."
  type        = string
  default     = null
}

variable "workers" {
  description = "Number of worker nodes. Three gives JetStream and Postgres real replicas."
  type        = number
  default     = 3
}

variable "kubeconfig_path" {
  description = "Where to write the kubeconfig. Null keeps it out of the default ~/.kube/config."
  type        = string
  default     = null
}
