variable "name" {
  description = "Name prefix for IAM roles (e.g. devops-home-lab-prod)"
  type        = string
}

variable "region" {
  description = "AWS Region"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID of the cluster (AWS Load Balancer Controller)"
  type        = string
}

variable "secrets_manager_arns" {
  description = "Secrets Manager ARNs that External Secrets Operator can read"
  type        = list(string)
}

variable "chart_versions" {
  description = "Versions of Helm charts (updated by Renovate - see \"# renovate:\" comments)"
  type = object({
    # renovate: datasource=helm depName=argo-cd registryUrl=https://argoproj.github.io/argo-helm
    argocd = optional(string, "10.19.0")
    # renovate: datasource=helm depName=aws-load-balancer-controller registryUrl=https://aws.github.io/eks-charts
    aws_load_balancer_controller = optional(string, "3.6.3")
    # renovate: datasource=helm depName=external-secrets registryUrl=https://charts.external-secrets.io
    external_secrets = optional(string, "2.15.0")
    # renovate: datasource=helm depName=reloader registryUrl=https://stakater.github.io/stakater-charts
    reloader = optional(string, "2.2.21")
    # renovate: datasource=docker depName=public.ecr.aws/karpenter/karpenter
    karpenter = optional(string, "1.15.4")
  })
  default = {}
}

variable "gitops" {
  description = "Git repository with ArgoCD App of Apps chart"
  type = object({
    repo_url        = string
    target_revision = optional(string, "main")
    path            = optional(string, "k8s/argocd/apps")
  })
}

variable "apps_values" {
  description = "Values for App of Apps chart - infrastructure data for applications (DB host, secret ARN, etc.)"
  type        = any
  default     = {}
}

variable "karpenter" {
  description = "Karpenter nodes for apps: where they live, AMI, max total vCPU"
  type = object({
    subnet_ids        = list(string)
    security_group_id = string
    # By hand: SSM /aws/service/eks/optimized-ami/<k8s>/amazon-linux-2023/x86_64/standard/recommended/release_version
    ami_alias = optional(string, "al2023@v20261204")
    cpu_limit = optional(number, 8)
  })

  validation {
    condition     = length(var.karpenter.subnet_ids) > 0
    error_message = "Karpenter needs at least one subnet."
  }
}
