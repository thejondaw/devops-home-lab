# Variable - AWS Region
variable "region" {
  description = "AWS Region"
  type        = string
}

# Variable - S3 Bucket - Terraform State
variable "state_bucket" {
  description = "Name of the existing S3 bucket for terraform state"
  type        = string
}

# ======================= ECR ======================== #

# Variable - ECR Repositories
variable "ecr_repositories" {
  description = "Names of ECR repositories for application images"
  type        = list(string)
  default     = ["devops-lab/api", "devops-lab/web"]
}

# Variable - ECR - Images to keep
variable "ecr_keep_images" {
  description = "How many images to keep in each ECR repository"
  type        = number
  default     = 20
}

# ================ GITHUB ACTIONS OIDC =============== #

# Variable - GitHub OIDC subject prefix of the repository allowed to assume the CI role (immutable IDs)
variable "github_oidc_subject_prefix" {
  description = "OIDC sub claim prefix of the repository: gh api repos/<owner>/<repo>/actions/oidc/customization/sub -> sub_claim_prefix"
  type        = string
}

# ================ ALERTS & BUDGETS ================== #

# Variable - Alerts Email
variable "alert_email" {
  description = "Email for CloudWatch alarms & budget alerts (empty = no email subscription & no budget)"
  type        = string
  default     = ""
}

# Variable - Monthly Budget
variable "budget_limit" {
  description = "Monthly budget limit in USD"
  type        = string
  default     = "150"
}
