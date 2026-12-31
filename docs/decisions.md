# Infrastructure decisions

## 2026-12-17: First shared cloud is Google Cloud

Decided by Nick (issue #1). The shared dev cluster runs on GKE. That sets the defaults below; each is an issue.

| Need | Google Cloud choice |
|---|---|
| Cluster | GKE Standard, 3 nodes minimum (#3). Dev is zonal on Spot nodes for cost; `location` takes a region for production |
| OpenTofu state | GCS bucket with object versioning and native locking, plus OpenTofu state encryption with a Cloud KMS key (#2) |
| Object storage | GCS buckets. Flyerbase uses them over the S3 API with an HMAC key ([below](#2026-12-30-s3-keys-for-the-buckets)); other clients get IAM straight to their Kubernetes service account (#4) |
| Pod access to cloud | GKE Workload Identity Federation, no static keys (#4) |
| CI to cloud | GitHub OIDC through Workload Identity Federation (#5) |
| DNS | Cloud DNS zone for ExternalDNS and cert-manager (#4) |

## 2026-12-31: A production example, not a second environment

`envs/production` is code to copy (flyerbase issue #1253). CI tests it offline and never
applies it; the maintainers run one cluster, `envs/dev`.

- Object versioning takes the place of Google's soft delete in its buckets. Both would add
  up, and an erased person has to be gone after 30 days (flyerbase ADR-0014).
- Only the bucket with Postgres backups has a retention. An erasure rewrites the event
  archive, which a retention would hinder. The module asks for versioning with a retention,
  because Barman writes a backup's `backup.info` twice.
- The lock on the retention is off, since it can never be undone.

## 2026-12-17: GKE module details

- Dev cluster is zonal with three Spot `e2-standard-4` nodes. A zonal control plane falls
  under the GKE free tier, and Spot cuts node cost sharply. Production would set
  `location` to a region and `spot = false`.
- Nodes are private behind Cloud NAT. The control plane keeps a public endpoint so CI
  and laptops can reach it; `master_authorized_networks` can narrow it.
- Dataplane V2 (eBPF, Cilium based) enforces NetworkPolicy.
- GKE's own Gateway API controller stays off. Envoy Gateway owns the Gateway API CRDs
  and is exposed by a LoadBalancer Service, which GKE backs with a passthrough Network
  Load Balancer.
- Workload Identity Federation for GKE with direct `principal://` IAM bindings to
  Kubernetes service accounts, so no Google service accounts to impersonate.
- CI uses two service accounts: `tofu-plan` (read-only, every PR) and `tofu-apply`
  (only the protected `dev` GitHub environment).

Known follow-up: PR plans refresh the Argo CD Helm releases, which needs read access
to Helm release secrets in the `argocd` namespace. Grant `tofu-plan` a Kubernetes
RoleBinding for that once the cluster exists.

## 2026-12-30: S3 keys for the buckets

The first decision was "no HMAC keys, native clients". Flyerbase decided the opposite in its
[ADR-0007](https://github.com/ns-consult/flyerbase/blob/main/docs/adr/0007-object-store.md): one S3
client for every store. So the module granted access that no service could use, and the chart asked
for a Secret that nothing made (ns-consult/flyerbase#1207).

- One service account, `flyerbase-s3`, has `roles/storage.objectUser` on the buckets with `s3`
  and one HMAC key. It is one for all of them, because the archiver, which erases a person's
  files on request, uses both buckets with the same key.
- The key is in the OpenTofu state, which is encrypted with the Cloud KMS key.
- A native client with Workload Identity would need no key. It would also be a second client for
  Storage, hosting, the log archive and Iceberg to test and keep. Reopen this if an organization
  policy (`storage.restrictAuthTypes`) forbids HMAC keys.
