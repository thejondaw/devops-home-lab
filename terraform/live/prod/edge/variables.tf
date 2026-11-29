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

# ===================== TARGET ======================= #

# Variable - Target Configuration
variable "target" {
  description = "Application behind ALB: pod port & health check path"
  type = object({
    port              = number
    health_check_path = optional(string, "/")
  })
}

# ==================== CLOUDFRONT ==================== #

# Variable - CloudFront Configuration
variable "cloudfront_configuration" {
  description = "CloudFront settings: price class & paths with static content (cached)"
  type = object({
    price_class  = optional(string, "PriceClass_100")
    static_paths = optional(list(string), [])
  })
  default = {}
}
