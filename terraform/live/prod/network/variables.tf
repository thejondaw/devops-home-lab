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

# ===================== NETWORK ====================== #

# Variable - VPC & Subnets
variable "vpc_configuration" {
  description = "VPC CIDR, AZs & subnet CIDRs per tier (one subnet per AZ, same order as azs)"
  type = object({
    cidr = string
    azs  = list(string)
    subnets = object({
      public   = list(string)
      app      = list(string)
      database = list(string)
    })
  })
}
