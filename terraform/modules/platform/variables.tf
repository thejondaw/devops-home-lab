# Variable - Name Prefix
variable "name" {
  description = "Name prefix for IAM roles (e.g. devops-pet-project-prod)"
  type        = string
}

# Variable - AWS Region
variable "region" {
  description = "AWS Region"
  type        = string
}

# ===================== CLUSTER ====================== #

# Variable - Cluster Name
variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

# Variable - VPC ID
variable "vpc_id" {
  description = "VPC ID of the cluster (AWS Load Balancer Controller)"
  type        = string
}

# ===================== SECRETS ====================== #

# Variable - Secrets - Allowed ARNs
variable "secrets_manager_arns" {
  description = "Secrets Manager ARNs that External Secrets Operator can read"
  type        = list(string)
}

# ================== CHART VERSIONS ================== #

# Variable - Helm Chart Versions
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
  })
  default = {}
}

# ===================== GITOPS ======================= #

# Variable - GitOps Source
variable "gitops" {
  description = "Git repository with ArgoCD App of Apps chart"
  type = object({
    repo_url        = string
    target_revision = optional(string, "master")
    path            = optional(string, "k8s/argocd/apps")
  })
}

# Variable - App of Apps Values
variable "apps_values" {
  description = "Values for App of Apps chart - infrastructure data for applications (DB host, secret ARN, etc.)"
  type        = any
  default     = {}
}
