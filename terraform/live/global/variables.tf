variable "region" {
  description = "AWS Region"
  type        = string
}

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
}

variable "budget_limit" {
  description = "Monthly budget limit in USD"
  type        = string
  default     = "150"
}
