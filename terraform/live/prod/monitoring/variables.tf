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

# ===================== ALARMS ======================= #

# Variable - Alarm Thresholds (empty = module defaults)
variable "thresholds" {
  description = "CloudWatch alarm thresholds (see modules/monitoring for defaults)"
  type        = map(number)
  default     = {}
}
