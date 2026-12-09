variable "cluster_name" {
  description = "Name of the EKS cluster (also used as prefix for IAM roles & logs)"
  type        = string
}

variable "cluster_subnet_ids" {
  description = "Subnets for EKS control plane ENIs (at least 2 AZs)"
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Private subnets for worker nodes"
  type        = list(string)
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

  validation {
    condition     = can(regex("^1\\.(3[4-9])$", var.eks_configuration.version))
    error_message = "Kubernetes version must be between 1.34 and 1.39 (EKS standard support)."
  }
}

variable "log_retention_days" {
  description = "Retention for control plane & Container Insights logs"
  type        = number
  default     = 7
}

variable "admin_principal_arns" {
  description = "IAM users/roles with cluster-admin access (Terraform runner must be in the list)"
  type        = list(string)
  default     = []
}

variable "viewer_principal_arns" {
  description = "IAM roles with read-only cluster access (CI plan)"
  type        = list(string)
  default     = []

  validation {
    condition     = length(setintersection(var.viewer_principal_arns, var.admin_principal_arns)) == 0
    error_message = "Principal can NOT be admin and viewer - one access entry per principal."
  }
}
