output "alerts_topic_arn" {
  description = "SNS topic for CloudWatch alarms"
  value       = aws_sns_topic.alerts.arn
}

output "ci_role_arns" {
  description = "CI role ARNs by purpose: apply, plan, audit (repo variables AWS_<PURPOSE>_ROLE_ARN)"
  value       = { for k, r in aws_iam_role.ci : k => r.arn }
}

output "backup" {
  description = "AWS Backup vault & service role - on-demand backup & restore test (ansible/backup.yml, restore-test.yml)"
  value = {
    vault          = aws_backup_vault.this.name
    role_arn       = aws_iam_role.backup.arn
    retention_days = var.backup_retention_days
  }
}
