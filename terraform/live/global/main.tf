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

# CI role - OIDC, NO static keys
resource "aws_iam_role" "github_actions" {
  name = "devops-home-lab-github-actions"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            # Immutable subject (owner & repo IDs) - recreated repo with same name gets NO access
            "token.actions.githubusercontent.com:sub" = "${var.github_oidc_subject_prefix}:*"
          }
        }
      }
    ]
  })
}

# Admin - Terraform creates IAM, VPC, EKS, RDS
resource "aws_iam_role_policy_attachment" "github_actions_admin" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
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
