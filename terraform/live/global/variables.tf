variable "state_bucket" {
  description = "Name of the existing S3 bucket for terraform state"
  type        = string
}

variable "github_oidc_subject_prefix" {
  description = "OIDC sub claim prefix of the repository: gh api repos/<owner>/<repo>/actions/oidc/customization/sub -> sub_claim_prefix"
  type        = string
}

variable "alert_email" {
  description = "Email for CloudWatch alarms & budget alerts (empty = no email subscription & no budget)"
  type        = string
  default     = ""
  sensitive   = true # Personal - masked in plan & CI logs
}

variable "budget_limit" {
  description = "Monthly budget limit in USD"
  type        = string
  default     = "150"
}

variable "backup_retention_days" {
  description = "Days AWS Backup keeps recovery points (daily plan & on-demand before destroy)"
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "Retention must be 1-35 days."
  }
}
