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

# ============ EKS CLUSTER CONFIGURATION ============= #

# Variable - EKS Configuration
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

# Variable - Cluster Admins
variable "admin_principal_arns" {
  description = "IAM users/roles with cluster-admin access (GitHub Actions role is added automatically)"
  type        = list(string)
  default     = []
}
