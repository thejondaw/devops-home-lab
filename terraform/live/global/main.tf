# State bucket - created by make bootstrap
data "aws_s3_bucket" "terraform_state" {
  bucket = var.state_bucket
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = data.aws_s3_bucket.terraform_state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = data.aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket = data.aws_s3_bucket.terraform_state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# CI roles - OIDC, NO static keys. Subject decides role: who runs WHAT (ADR-0010)
# Immutable subject prefix (owner & repo IDs) - recreated repo with same name gets NO access
locals {
  ci_roles = {
    # Environment-gated: prod = required reviewers, nightly = develop branch ONLY
    apply = {
      subjects = ["environment:prod", "environment:nightly"]
      policies = ["arn:aws:iam::aws:policy/AdministratorAccess"] # Creates IAM, VPC, EKS, RDS
    }
    # Any branch & PR - read ONLY. State readable: plan needs it
    plan = {
      subjects = ["ref:refs/heads/*", "pull_request"]
      policies = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
    }
    # Prowler from default branch ONLY
    audit = {
      subjects = ["ref:refs/heads/develop"]
      policies = [
        "arn:aws:iam::aws:policy/SecurityAudit",
        "arn:aws:iam::aws:policy/job-function/ViewOnlyAccess"
      ]
    }
  }

  ci_role_policies = merge([
    for role, cfg in local.ci_roles : { for arn in cfg.policies : "${role}/${basename(arn)}" => { role = role, arn = arn } }
  ]...)
}

data "aws_iam_policy_document" "ci_trust" {
  for_each = local.ci_roles

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # StringLike ONLY for wildcard subjects - exact match for apply & audit
    condition {
      test     = anytrue([for s in each.value.subjects : strcontains(s, "*")]) ? "StringLike" : "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [for s in each.value.subjects : "${var.github_oidc_subject_prefix}:${s}"]
    }
  }
}

resource "aws_iam_role" "ci" {
  for_each = local.ci_roles

  name                 = "devops-home-lab-ci-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.ci_trust[each.key].json
  max_session_duration = 7200 # Apply ~40 min - 1h default could expire mid-apply
}

resource "aws_iam_role_policy_attachment" "ci" {
  for_each = local.ci_role_policies

  role       = aws_iam_role.ci[each.value.role].name
  policy_arn = each.value.arn
}

# Account-wide: NO bucket goes public, even by mistake. Nothing here needs public S3 (Prowler CIS)
resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Global - email subscription survives environment recreation
resource "aws_sns_topic" "alerts" {
  name = "devops-home-lab-alerts"
}

# AWS sends confirmation email ONCE
resource "aws_sns_topic_subscription" "alerts_email" {
  count = nonsensitive(var.alert_email != "") ? 1 : 0 # Email hidden, "is set" is NOT secret

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ONLY with email
resource "aws_budgets_budget" "monthly" {
  count = nonsensitive(var.alert_email != "") ? 1 : 0 # Email hidden, "is set" is NOT secret

  name         = "devops-home-lab-monthly"
  budget_type  = "COST"
  limit_amount = var.budget_limit
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }
}

# ============== Backups (ADR-0015) ============== #

# Global - recovery points survive nightly destroy. RDS automated backups die WITH the instance
resource "aws_backup_vault" "this" {
  #checkov:skip=CKV_AWS_166:AWS-managed key - CMK adds $1/month, NO cross-account sharing here
  name = "devops-home-lab"
}

resource "aws_backup_plan" "daily" {
  name = "devops-home-lab-daily"

  rule {
    rule_name         = "daily"
    target_vault_name = aws_backup_vault.this.name
    schedule          = "cron(0 5 * * ? *)" # 05:00 UTC - BEFORE nightly destroy (08:00), when environment is up
    start_window      = 60
    completion_window = 180

    lifecycle {
      delete_after = var.backup_retention_days
    }
  }
}

data "aws_iam_policy_document" "backup_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup" {
  name               = "devops-home-lab-backup"
  assume_role_policy = data.aws_iam_policy_document.backup_trust.json
}

resource "aws_iam_role_policy_attachment" "backup" {
  for_each = toset([
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup",
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores",
  ])

  role       = aws_iam_role.backup.name
  policy_arn = each.value
}

# By tag - new environment's RDS joins plan with NO global change
resource "aws_backup_selection" "tagged" {
  name         = "tag-backup-daily"
  plan_id      = aws_backup_plan.daily.id
  iam_role_arn = aws_iam_role.backup.arn

  selection_tag {
    type  = "STRINGEQUALS"
    key   = "Backup"
    value = "daily"
  }
}
