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

variable "thresholds" {
  description = "CloudWatch alarm thresholds (see modules/monitoring for defaults)"
  type        = map(number)
  default     = {}
}
