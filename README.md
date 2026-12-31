# flyerbase-infra

OpenTofu for the clusters and cloud resources that run
[Flyerbase](https://github.com/ns-consult/flyerbase), the open source,
event-driven, Firebase-style platform on Kubernetes.

Built by [Nick Stoddart](https://nickstoddart.com).

## What lives here, and what does not

| This repo (OpenTofu) | The flyerbase repo (GitOps) |
|---|---|
| Kubernetes clusters, node pools, networking | Helm charts, manifests and operators for the platform |
| DNS zones, object storage buckets, cloud IAM, KMS | NATS JetStream, Knative, CloudNativePG, OpenFGA, Envoy Gateway |
| Installing Argo CD and pointing it at the flyerbase repo | Everything Argo CD syncs after that |

The boundary is the `argocd-bootstrap` module. OpenTofu stops once Argo CD is
running, so the platform can be installed on any cluster, including ones this
repo did not create.

## Layout

```
bootstrap/            one-time GCP setup: state bucket, KMS key, GitHub OIDC
modules/
  kind-cluster/       local cluster in Docker
  gke-cluster/        GKE Standard: private Spot nodes, Dataplane V2, Workload Identity
  gcp-platform/       buckets, Cloud DNS zone, IAM for Kubernetes service accounts
  github-oidc/        Workload Identity Federation for GitHub Actions
  argocd-bootstrap/   Argo CD plus the root Application
envs/
  local/              kind + Argo CD on your laptop
  dev/                shared dev on GKE: zonal, Spot, state in GCS encrypted with KMS
  production/         an example to copy: regional, three zones, protected backups
```

Every cluster module returns the same outputs (`name`, `endpoint`,
`cluster_ca_certificate`, `client_auth`), so a cloud module can replace
`kind-cluster` in an env without touching the bootstrap.

## Quick start

Needs Docker and [OpenTofu](https://opentofu.org) (version in `.opentofu-version`).

```sh
tofu -chdir=envs/local init
tofu -chdir=envs/local apply
export KUBECONFIG=$PWD/envs/local/kubeconfig
kubectl -n argocd get pods
```

Tear down with `tofu -chdir=envs/local destroy`.

The flyerbase repo's `make dev-up` creates the same cluster (name, ports, nodes and
node image) without Argo CD, for a faster inner loop, and installs the platform
directly. Either path works; `make dev-up` reuses a `flyerbase` cluster made here.
See [docs/dev.md](https://github.com/ns-consult/flyerbase/blob/main/docs/dev.md).

## Google Cloud dev environment

1. Run [`bootstrap/`](bootstrap/README.md) once in the project.
2. Copy `envs/dev/dev.tfvars.example` to `envs/dev/dev.tfvars` and fill it in.
3. `tofu -chdir=envs/dev init -var-file=dev.tfvars && tofu -chdir=envs/dev apply -var-file=dev.tfvars`

After that, CI takes over: pull requests get a `tofu plan` comment, and merges to
`main` apply through the protected `dev` GitHub environment. Both authenticate
with GitHub OIDC, so there are no service account keys anywhere.

Cost profile for dev: one zonal cluster (the GKE free tier covers one zonal
control plane per billing account), three `e2-standard-4` Spot nodes, Cloud NAT,
and buckets in the cluster's region. Spot nodes can all be reclaimed at once, so
dev data must survive a full restart.

Argo CD gets the cloud facts it needs (bucket names, DNS zone) as annotations on
its in-cluster cluster secret, so ApplicationSets in the flyerbase repo can read
them with the cluster generator instead of hard-coding them.

### The key for the buckets

Flyerbase's Storage API, hosting and log archive read and write over the S3 API. The platform
module makes one HMAC key that can use those buckets and nothing else. Put it where
Flyerbase's chart looks for it (`storage.s3.credentialsSecret`):

```sh
tofu -chdir=envs/dev output -json s3_key |
  jq -r 'to_entries[] | "\(.key)=\(.value)"' |
  kubectl -n NAMESPACE create secret generic flyerbase-storage-s3 --from-env-file=/dev/stdin
```

and set the chart's `storage.bucket` and `archive.bucket` to the buckets' names (`tofu -chdir=envs/dev output buckets`).

## Production

[`envs/production`](envs/production/README.md) is an example to copy: a regional control
plane, on-demand nodes in three zones, deletion protection, backups and the event log's
archive in a second region, and metrics. Its README says which settings it needs and what it
costs while idle, about $700 a month. Nothing in this repository applies it.

## State

`envs/local` keeps local state. `envs/dev` and `envs/production` keep state in GCS (native locking)
and encrypt it with OpenTofu state encryption, using a data key wrapped by
Cloud KMS. Plans are encrypted the same way.

## Tests

`tofu test` in `modules/gke-cluster`, `modules/gcp-platform` and `envs/production`
(`tofu -chdir=envs/production test`) runs offline against mocked providers. CI runs them with `validate`.

## Argo CD access to the flyerbase repo

The root Application reads `git@github.com:ns-consult/flyerbase.git` over SSH with a
read-only GitHub deploy key. The private half lives only in the cluster, never in
state or CI:

```sh
ssh-keygen -t ed25519 -N "" -C "argocd flyer-base" -f argocd-deploy-key
gh repo deploy-key add argocd-deploy-key.pub --repo ns-consult/flyerbase --title "Argo CD (read-only)"
kubectl -n argocd create secret generic repo-flyerbase \
  --from-literal=type=git \
  --from-literal=url=git@github.com:ns-consult/flyerbase.git \
  --from-file=sshPrivateKey=argocd-deploy-key
kubectl -n argocd label secret repo-flyerbase argocd.argoproj.io/secret-type=repository
rm argocd-deploy-key
```

Deploy keys must be allowed in the org's member privileges. Once `flyerbase` is
public, Argo CD can read it over HTTPS (`https://github.com/ns-consult/flyerbase.git`)
with no key at all; the SSH key only matters while the repo is private.
