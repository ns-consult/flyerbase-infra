# The hand-off point between this repo and the flyerbase repo.
# OpenTofu installs Argo CD and one root Application. From then on Argo CD
# syncs the platform (NATS, Knative, CloudNativePG, Flyerbase itself) from the
# flyerbase repo. OpenTofu never manages workloads inside the cluster.

resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  wait             = true

  # Registers the cluster Argo CD runs in as a labelled, annotated cluster secret,
  # so ApplicationSets can read cloud facts (bucket names, DNS zone) from it.
  values = length(var.cluster_annotations) + length(var.cluster_labels) == 0 ? [] : [yamlencode({
    configs = {
      clusterCredentials = {
        (var.cluster_name) = {
          server      = "https://kubernetes.default.svc"
          labels      = var.cluster_labels
          annotations = var.cluster_annotations
          config      = { tlsClientConfig = { insecure = false } }
        }
      }
    }
  })]
}

resource "helm_release" "root_app" {
  count = var.platform_repo_url == null ? 0 : 1

  name       = "flyerbase-root"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version

  values = [yamlencode({
    applications = {
      flyerbase-root = {
        namespace = "argocd"
        project   = "default"
        source = {
          repoURL        = var.platform_repo_url
          targetRevision = var.platform_repo_revision
          path           = var.platform_repo_path
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }
        syncPolicy = {
          automated = { prune = true, selfHeal = true }
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
