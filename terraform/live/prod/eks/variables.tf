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


variable "eks_configuration" {
  description = "EKS cluster & node group configuration"
  type = object({
    version        = string
    min_size       = number
    max_size       = number
    instance_types = list(string)
    disk_size      = number
    capacity_type  = optional(string, "SPOT")
  })
}

variable "admin_principal_arns" {
  description = "IAM users/roles with cluster-admin access (GitHub Actions role is added automatically)"
  type        = list(string)
  default     = []
}

# From dependencies (terragrunt.hcl)

variable "ci_apply_role_arn" {
  description = "CI apply role - always cluster admin (global)"
  type        = string
}

variable "ci_plan_role_arn" {
  description = "CI plan role - read-only cluster access (global)"
  type        = string
}

variable "subnet_ids" {
  description = "Private app subnets for control plane ENIs & nodes (network)"
  type        = list(string)
}
