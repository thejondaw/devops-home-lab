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

# ============== DATABASE CONFIGURATION ============== #

# Variable - Database Configuration
variable "db_configuration" {
  description = "Database configuration settings (see modules/database for all options)"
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
}
