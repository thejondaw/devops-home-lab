output "url" {
  description = "Public HTTPS URL of the application"
  value       = "https://${aws_cloudfront_distribution.main.domain_name}"
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (e.g. for cache invalidation)"
  value       = aws_cloudfront_distribution.main.id
}

output "target_group_arn" {
  description = "Target group for TargetGroupBinding in Kubernetes"
  value       = aws_lb_target_group.app.arn
}

output "alb_arn_suffix" {
  description = "ALB ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = aws_lb.main.arn_suffix
}

output "target_group_arn_suffix" {
  description = "Target group ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = aws_lb_target_group.app.arn_suffix
}

output "alb_dns_name" {
  description = "ALB DNS name - smoke test checks it is NOT reachable directly"
  value       = aws_lb.main.dns_name
}
