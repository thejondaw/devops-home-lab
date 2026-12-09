variable "name" {
  description = "Name prefix for all resources (e.g. devops-home-lab-prod)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for ALB & target group"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnets for ALB (at least 2 AZs)"
  type        = list(string)
}

variable "backend_security_group_id" {
  description = "Security group of pods/nodes (EKS cluster SG) - ALB is allowed to reach app port"
  type        = string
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
    price_class  = optional(string, "PriceClass_100") # North America & Europe - cheapest
    static_paths = optional(list(string), [])
  })
  default = {}
}
