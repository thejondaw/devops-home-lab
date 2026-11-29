# Variable - AWS Region
variable "region" {
  description = "AWS Region"
  type        = string
}

# Variable - Environment
variable "environment" {
  description = "Environment name (dev, stage, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Environment must be dev, stage, or prod."
  }
}

# Variable - S3 Bucket - Terraform State
variable "state_bucket" {
  description = "S3 bucket with terraform state of other components"
  type        = string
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
