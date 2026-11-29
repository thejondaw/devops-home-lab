# Output - Application URL
output "url" {
  description = "Public HTTPS URL of the application"
  value       = module.edge.url
}

# Output - CloudFront - Distribution ID
output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (e.g. for cache invalidation)"
  value       = module.edge.cloudfront_distribution_id
}

# Output - Target Group ARN
output "target_group_arn" {
  description = "Target group for TargetGroupBinding in Kubernetes"
  value       = module.edge.target_group_arn
}

# Output - ALB - ARN Suffix
output "alb_arn_suffix" {
  description = "ALB ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = module.edge.alb_arn_suffix
}

# Output - Target Group - ARN Suffix
output "target_group_arn_suffix" {
  description = "Target group ARN suffix - dimension for CloudWatch metrics & alarms"
  value       = module.edge.target_group_arn_suffix
}
