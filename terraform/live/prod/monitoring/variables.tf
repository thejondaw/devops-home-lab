variable "environment" {
  description = "Environment name (dev, stage, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Environment must be dev, stage, or prod."
  }
}


variable "thresholds" {
  description = "CloudWatch alarm thresholds (see modules/monitoring for defaults)"
  type        = map(number)
  default     = {}
}

# From dependencies (terragrunt.hcl)

variable "sns_topic_arn" {
  description = "Alerts topic (global)"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name (eks)"
  type        = string
}

variable "db_identifier" {
  description = "RDS instance identifier (database)"
  type        = string
}

variable "alb" {
  description = "ALB & target group ARN suffixes - CloudWatch dimensions (edge)"
  type = object({
    arn_suffix              = string
    target_group_arn_suffix = string
  })
}
