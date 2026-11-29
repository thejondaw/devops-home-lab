# Output - ArgoCD - Access
output "argocd_access" {
  description = "Command to open ArgoCD UI (https://localhost:8080)"
  value       = "kubectl -n argocd port-forward svc/argocd-server 8080:443"
}

# Output - ClusterSecretStore - Name
output "cluster_secret_store_name" {
  description = "ClusterSecretStore name for ExternalSecret resources"
  value       = "aws-secrets-manager"
}

# Output - ARN - AWS Load Balancer Controller
output "aws_lb_controller_role_arn" {
  description = "IAM role of AWS Load Balancer Controller"
  value       = module.aws_lb_controller_pod_identity.iam_role_arn
}

# Output - ARN - External Secrets
output "external_secrets_role_arn" {
  description = "IAM role of External Secrets Operator"
  value       = module.external_secrets_pod_identity.iam_role_arn
}
