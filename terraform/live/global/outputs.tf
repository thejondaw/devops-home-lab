output "alerts_topic_arn" {
  description = "SNS topic for CloudWatch alarms"
  value       = aws_sns_topic.alerts.arn
}

output "github_actions_role_arn" {
  description = "IAM role ARN for GitHub Actions (aws-actions/configure-aws-credentials: role-to-assume)"
  value       = aws_iam_role.github_actions.arn
}
