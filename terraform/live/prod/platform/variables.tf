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

variable "state_bucket" {
  description = "S3 bucket with terraform state of other components"
  type        = string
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
