# ============== ArgoCD =============== #

# NO public LoadBalancer - port-forward ONLY
resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.chart_versions.argocd

  atomic           = true # Failed install rolled back - apply can be re-run
  namespace        = "argocd"
  create_namespace = true

  values = [<<-EOF
    server:
      service:
        type: ClusterIP

    dex:
      enabled: false

    controller:
      replicas: 1
      resources:
        limits:
          cpu: 200m
          memory: 256Mi
        requests:
          cpu: 100m
          memory: 128Mi

    redis:
      resources:
        limits:
          cpu: 100m
          memory: 128Mi
        requests:
          cpu: 50m
          memory: 64Mi
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [helm_release.aws_lb_controller]
}

# ===== AWS Load Balancer Controller ===== #

module "aws_lb_controller_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  name                            = "${var.name}-aws-lb-controller"
  use_name_prefix                 = false # Full name - prefix is limited to 38 chars
  attach_aws_lb_controller_policy = true

  associations = {
    controller = {
      cluster_name    = var.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

resource "helm_release" "aws_lb_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_versions.aws_load_balancer_controller

  atomic    = true # Failed install rolled back - apply can be re-run
  namespace = "kube-system"

  values = [<<-EOF
    clusterName: ${var.cluster_name}
    region: ${var.region}
    vpcId: ${var.vpc_id}
    serviceAccount:
      create: true
      name: aws-load-balancer-controller
  EOF
  ]

  depends_on = [module.aws_lb_controller_pod_identity]
}

# ========= External Secrets ========== #

module "external_secrets_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  name                                  = "${var.name}-external-secrets"
  use_name_prefix                       = false # Full name - prefix is limited to 38 chars
  attach_external_secrets_policy        = true
  external_secrets_secrets_manager_arns = var.secrets_manager_arns

  associations = {
    operator = {
      cluster_name    = var.cluster_name
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
  }
}

# Secrets Manager -> Kubernetes Secrets
resource "helm_release" "external_secrets" {
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  version    = var.chart_versions.external_secrets

  atomic           = true # Failed install rolled back - apply can be re-run
  namespace        = "external-secrets"
  create_namespace = true

  values = [<<-EOF
    installCRDs: true
    serviceAccount:
      create: true
      name: external-secrets
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [module.external_secrets_pod_identity, helm_release.aws_lb_controller]
}

resource "kubectl_manifest" "cluster_secret_store" {
  yaml_body = <<-EOF
    apiVersion: external-secrets.io/v1
    kind: ClusterSecretStore
    metadata:
      name: aws-secrets-manager
    spec:
      provider:
        aws:
          service: SecretsManager
          region: ${var.region}
  EOF

  depends_on = [helm_release.external_secrets]
}

# ============== Reloader ============== #

# Restarts pods on Secret change (RDS password rotation)
resource "helm_release" "reloader" {
  name       = "reloader"
  repository = "https://stakater.github.io/stakater-charts"
  chart      = "reloader"
  version    = var.chart_versions.reloader

  atomic    = true # Failed install rolled back - apply can be re-run
  namespace = "kube-system"

  values = [<<-EOF
    reloader:
      deployment:
        resources:
          limits:
            cpu: 50m
            memory: 64Mi
          requests:
            cpu: 10m
            memory: 32Mi
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [helm_release.aws_lb_controller]
}

# ========== ArgoCD - App of Apps ========== #

# Root app - LAST created, FIRST deleted: finalizer removes apps while controllers still run
resource "kubectl_manifest" "argocd_root_app" {
  yaml_body = yamlencode({
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name       = "apps"
      namespace  = "argocd"
      finalizers = ["resources-finalizer.argocd.argoproj.io"]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.gitops.repo_url
        targetRevision = var.gitops.target_revision
        path           = var.gitops.path
        helm = {
          valuesObject = merge(var.apps_values, {
            repoURL        = var.gitops.repo_url
            targetRevision = var.gitops.target_revision
          })
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "argocd"
      }
      syncPolicy = {
        automated = {
          prune    = true
          selfHeal = true
        }
      }
    }
  })

  # Destroy waits for finalizer
  wait = true

  depends_on = [
    helm_release.argocd,
    helm_release.aws_lb_controller,
    helm_release.reloader,
    kubectl_manifest.cluster_secret_store
  ]
}
