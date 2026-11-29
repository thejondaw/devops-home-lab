# Variable - Name Prefix
variable "name" {
  description = "Name prefix for all resources (e.g. devops-pet-project-prod)"
  type        = string
}

# ===================== NETWORK ====================== #

# Variable - VPC ID
variable "vpc_id" {
  description = "VPC ID for database security group"
  type        = string
}

# Variable - Subnets
variable "subnet_ids" {
  description = "Private subnets for DB subnet group (at least 2 AZs)"
  type        = list(string)
}

# Variable - Allowed Security Groups
variable "allowed_security_group_ids" {
  description = "Security groups allowed to connect to the database (e.g. EKS cluster SG)"
  type        = list(string)
}

# ============== DATABASE CONFIGURATION ============== #

# Variable - Database Configuration
variable "db_configuration" {
  description = "Database configuration settings"
  type = object({
    name                    = string
    username                = string
    port                    = optional(number, 5432)
    engine_version          = optional(string, "17")
    instance_class          = optional(string, "db.t4g.micro")
    allocated_storage       = optional(number, 20)
    backup_retention_period = optional(number, 7)
    deletion_protection     = optional(bool, false)
  })

  validation {
    condition     = var.db_configuration.port >= 1024 && var.db_configuration.port <= 65535
    error_message = "Database port must be between 1024 and 65535."
  }
}
