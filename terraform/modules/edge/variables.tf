# Variable - Name Prefix
variable "name" {
  description = "Name prefix for all resources (e.g. devops-pet-project-prod)"
  type        = string
}

# ===================== NETWORK ====================== #

# Variable - VPC ID
variable "vpc_id" {
  description = "VPC ID for ALB & target group"
  type        = string
}

# Variable - Public Subnets
variable "public_subnet_ids" {
  description = "Public subnets for ALB (at least 2 AZs)"
  type        = list(string)
}

# Variable - Backend Security Group
variable "backend_security_group_id" {
  description = "Security group of pods/nodes (EKS cluster SG) - ALB is allowed to reach app port"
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
    price_class  = optional(string, "PriceClass_100") # North America & Europe - cheapest
    static_paths = optional(list(string), [])
  })
  default = {}
}
