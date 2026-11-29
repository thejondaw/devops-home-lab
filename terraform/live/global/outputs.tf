# Output - ECR - Repository URLs
output "ecr_repository_urls" {
  description = "URLs of ECR repositories for application images"
  value       = { for name, repo in aws_ecr_repository.apps : name => repo.repository_url }
}

# Output - SNS - Alerts Topic ARN
output "alerts_topic_arn" {
  description = "SNS topic for CloudWatch alarms"
  value       = aws_sns_topic.alerts.arn
}

# Output - GitHub Actions - Role ARN
output "github_actions_role_arn" {
  description = "IAM role ARN for GitHub Actions (aws-actions/configure-aws-credentials: role-to-assume)"
  value       = aws_iam_role.github_actions.arn
}
