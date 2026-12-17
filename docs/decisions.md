# Infrastructure decisions

## 2026-12-17: First shared cloud is Google Cloud

Decided by Nick (issue #1). The shared dev cluster runs on GKE. That sets the defaults below; each is an issue.

| Need | Google Cloud choice |
|---|---|
| Cluster | GKE Standard, regional, 3 nodes minimum (#3) |
| OpenTofu state | GCS bucket with object versioning and native locking, plus OpenTofu state encryption with a Cloud KMS key (#2) |
| Object storage | GCS through its S3-compatible XML API with HMAC keys, or a GCS-native adapter in the Storage API (#4) |
| Pod access to cloud | GKE Workload Identity Federation, no static keys (#4) |
| CI to cloud | GitHub OIDC through Workload Identity Federation (#5) |
| DNS | Cloud DNS zone for ExternalDNS and cert-manager (#4) |
