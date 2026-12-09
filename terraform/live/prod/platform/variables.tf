variable "region" {
  description = "AWS Region"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, stage, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Environment must be dev, stage, or prod."
  }
}


variable "image_registry" {
  description = "Container registry with application images (<registry>/api, <registry>/web) - public GHCR, no pull secret"
  type        = string
}

variable "gitops" {
  description = "Git repository with ArgoCD App of Apps chart"
  type = object({
    repo_url        = string
    target_revision = optional(string, "main")
    path            = optional(string, "k8s/argocd/apps")
  })
}

# From dependencies (terragrunt.hcl)

variable "vpc_id" {
  description = "VPC ID (network)"
  type        = string
}

variable "cluster" {
  description = "EKS cluster access for helm & kubectl providers (eks)"
  type = object({
    name                  = string
    endpoint              = string
    certificate_authority = string
  })
}

variable "database" {
  description = "RDS connection data for apps (database)"
  type = object({
    host       = string
    port       = number
    name       = string
    secret_arn = string
  })
}

variable "app_url" {
  description = "Public CloudFront URL (edge)"
  type        = string
}

variable "target_group_arn" {
  description = "Target group for TargetGroupBinding (edge)"
  type        = string
}
