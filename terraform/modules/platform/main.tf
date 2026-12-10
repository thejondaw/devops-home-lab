# Terraform: AWS side (IAM, Pod Identity, SQS) + ArgoCD + root app. Add-ons themselves = ArgoCD apps (ADR-0014)

# ============== ArgoCD =============== #

resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.chart_versions.argocd

  atomic           = true # Failed install rolled back - apply can be re-run
  namespace        = "argocd"
  create_namespace = true

  # k8s/argocd/values.yaml - SAME file as local k3d
  values = [var.argocd_values]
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

# ============== Karpenter ============== #

# Controller role (Pod Identity), node role + access entry, SQS interruption queue + EventBridge rules
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 21.30"

  cluster_name = var.cluster_name

  iam_role_name                 = "${var.name}-karpenter"
  iam_role_use_name_prefix      = false
  node_iam_role_name            = "${var.name}-karpenter-node" # EC2NodeClass spec.role
  node_iam_role_use_name_prefix = false
  # Fluent Bit & CloudWatch agent use NODE role - without it app & Falco logs from these nodes NEVER reach CloudWatch
  node_iam_role_additional_policies = {
    CloudWatchAgentServerPolicy = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  }
  queue_name = "${var.name}-karpenter"

  # Controller policy > 6144 chars (managed policy limit) - inline allows 10240. Module docs suggest this for LimitExceeded
  enable_inline_policy = true

  create_pod_identity_association = true
  namespace                       = "kube-system"
  service_account                 = "karpenter"
}

# ============== Grafana ============== #

# Read-only CloudWatch metrics & logs. Official policy: https://grafana.com/docs/grafana/latest/datasources/aws-cloudwatch/#iam-policies
module "grafana_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  name                      = "${var.name}-grafana"
  use_name_prefix           = false
  attach_custom_policy      = true
  custom_policy_description = "Grafana - read CloudWatch metrics, alarms, logs"
  policy_statements = [
    {
      sid       = "Metrics"
      actions   = ["cloudwatch:DescribeAlarmsForMetric", "cloudwatch:DescribeAlarmHistory", "cloudwatch:DescribeAlarms", "cloudwatch:ListMetrics", "cloudwatch:GetMetricData", "cloudwatch:GetInsightRuleReport"]
      resources = ["*"]
    },
    {
      sid       = "Logs"
      actions   = ["logs:DescribeLogGroups", "logs:GetLogGroupFields", "logs:StartQuery", "logs:StopQuery", "logs:GetQueryResults", "logs:GetLogEvents"]
      resources = ["*"]
    },
    {
      sid       = "Resources"
      actions   = ["ec2:DescribeTags", "ec2:DescribeInstances", "ec2:DescribeRegions", "tag:GetResources"]
      resources = ["*"]
    }
  ]

  associations = {
    grafana = {
      cluster_name    = var.cluster_name
      namespace       = "monitoring"
      service_account = "grafana"
    }
  }
}

# ========== ArgoCD - App of Apps ========== #

locals {
  # Environment data for add-ons - merged over k8s/addons/<name>/values.yaml. NO account data in Git
  addons = {
    aws-load-balancer-controller = {
      values = { clusterName = var.cluster_name, region = var.region, vpcId = var.vpc_id }
    }
    karpenter = {
      values = { settings = { clusterName = var.cluster_name, interruptionQueue = module.karpenter.queue_name } }
    }
    karpenter-nodes = {
      values = {
        clusterName     = var.cluster_name
        nodeRole        = module.karpenter.node_iam_role_name
        subnetIds       = var.karpenter.subnet_ids
        securityGroupId = var.karpenter.security_group_id
        amiAlias        = var.karpenter.ami_alias
        cpuLimit        = var.karpenter.cpu_limit
      }
    }
    admission-policies = {
      values = { namespace = var.image_signing.namespace, images = var.image_signing.images, signerSubject = var.image_signing.signer_subject }
    }
    secret-store = {
      values = { region = var.region }
    }
    grafana = {
      values = { env = { AWS_REGION = var.region } }
    }
  }
}

# Root app - LAST created. Destroy: ansible/pre-destroy.yml deletes child apps in order FIRST, then this finalizer has nothing left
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
            nodeSelector   = { "karpenter.sh/nodepool" = "apps" } # k8s/addons/karpenter-nodes
            addons         = local.addons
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

  wait = true

  # IAM & Pod Identity BEFORE controllers start - NO crash loop on missing credentials
  depends_on = [
    helm_release.argocd,
    module.aws_lb_controller_pod_identity,
    module.external_secrets_pod_identity,
    module.grafana_pod_identity,
    module.karpenter
  ]
}
