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
modules/
  kind-cluster/       local cluster in Docker
  argocd-bootstrap/   Argo CD plus the root Application
envs/
  local/              kind + Argo CD on your laptop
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

## State

`envs/local` keeps local state. Shared environments will use a remote backend
with state encryption, which OpenTofu supports natively. See the issues.
