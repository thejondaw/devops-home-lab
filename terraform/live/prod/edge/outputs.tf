output "url" {
  description = "Public HTTPS URL of the application"
  value       = module.edge.url
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (e.g. for cache invalidation)"
  value       = module.edge.cloudfront_distribution_id
}

output "target_group_arn" {
  description = "Target group for TargetGroupBinding in Kubernetes"
  value       = module.edge.target_group_arn
}

output "alb_arn_suffix" {
  description = "ALB ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = module.edge.alb_arn_suffix
}

output "target_group_arn_suffix" {
  description = "Target group ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = module.edge.target_group_arn_suffix
}

output "alb_dns_name" {
  description = "ALB DNS name - smoke test checks it is NOT reachable directly"
  value       = module.edge.alb_dns_name
}
