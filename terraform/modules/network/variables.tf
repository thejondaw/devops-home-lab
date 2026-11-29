# Variable - Name Prefix
variable "name" {
  description = "Name prefix for all resources (e.g. devops-pet-project-prod)"
  type        = string
}

# ===================== NETWORK ====================== #

# Variable - VPC & Subnets
variable "vpc_configuration" {
  description = "VPC CIDR, AZs & subnet CIDRs per tier (one subnet per AZ, same order as azs)"
  type = object({
    cidr = string
    azs  = list(string)
    subnets = object({
      public   = list(string) # ALB, NAT
      app      = list(string) # EKS nodes & pods (private)
      database = list(string) # RDS (private)
    })
  })

  validation {
    condition     = can(cidrhost(var.vpc_configuration.cidr, 0))
    error_message = "Must be a valid IPv4 CIDR block."
  }

  validation {
    condition     = length(var.vpc_configuration.azs) >= 2
    error_message = "At least 2 AZs are required (EKS, ALB & RDS subnet groups)."
  }

  validation {
    condition = alltrue([
      for tier in values(var.vpc_configuration.subnets) : length(tier) == length(var.vpc_configuration.azs)
    ])
    error_message = "Each subnet tier must have one CIDR per AZ."
  }
}

# ===================== NAT ========================== #

# Variable - NAT Instance Type
variable "nat_instance_type" {
  description = "Instance type for fck-nat NAT instance"
  type        = string
  default     = "t4g.nano"
}
