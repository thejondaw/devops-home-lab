# Output - Application URL
output "url" {
  description = "Public HTTPS URL of the application"
  value       = "https://${aws_cloudfront_distribution.main.domain_name}"
}

# Output - CloudFront - Distribution ID
output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (e.g. for cache invalidation)"
  value       = aws_cloudfront_distribution.main.id
}

# Output - Target Group ARN
output "target_group_arn" {
  description = "Target group for TargetGroupBinding in Kubernetes"
  value       = aws_lb_target_group.app.arn
}

# Output - ALB - ARN Suffix
output "alb_arn_suffix" {
  description = "ALB ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = aws_lb.main.arn_suffix
}

# Output - Target Group - ARN Suffix
output "target_group_arn_suffix" {
  description = "Target group ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = aws_lb_target_group.app.arn_suffix
}
