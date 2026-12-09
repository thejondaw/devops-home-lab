output "alerts_topic_arn" {
  description = "SNS topic for CloudWatch alarms"
  value       = aws_sns_topic.alerts.arn
}

output "ci_role_arns" {
  description = "CI role ARNs by purpose: apply, plan, audit (repo variables AWS_<PURPOSE>_ROLE_ARN)"
  value       = { for k, r in aws_iam_role.ci : k => r.arn }
}
