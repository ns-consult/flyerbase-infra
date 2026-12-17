variable "name" {
  description = "Cluster name."
  type        = string
  default     = "flyerbase"
}

variable "node_image" {
  description = "kindest/node image. Pinned so every developer gets the same Kubernetes version. Keep in step with KIND_NODE_IMAGE in the flyerbase repo's deploy/dev/versions.env."
  type        = string
  default     = "kindest/node:v1.36.4@sha256:099e049362a1526b2db71494e1947aae99bd16290d7c895f2b7ea312e3cbfaed"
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
