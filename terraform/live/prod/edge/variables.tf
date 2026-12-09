variable "environment" {
  description = "Environment name (dev, stage, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Environment must be dev, stage, or prod."
  }
}


variable "target" {
  description = "Application behind ALB: pod port & health check path"
  type = object({
    port              = number
    health_check_path = optional(string, "/")
  })
}

variable "cloudfront_configuration" {
  description = "CloudFront settings: price class & paths with static content (cached)"
  type = object({
    price_class  = optional(string, "PriceClass_100")
    static_paths = optional(list(string), [])
  })
  default = {}
}

# From dependencies (terragrunt.hcl)

variable "vpc_id" {
  description = "VPC ID (network)"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnets for ALB (network)"
  type        = list(string)
}

variable "cluster_security_group_id" {
  description = "EKS cluster security group - ALB targets (eks)"
  type        = string
}
