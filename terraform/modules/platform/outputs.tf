output "argocd_access" {
  description = "Command to open ArgoCD UI (https://localhost:8080)"
  value       = "kubectl -n argocd port-forward svc/argocd-server 8080:443"
}

output "grafana_access" {
  description = "Command to open Grafana (http://localhost:3000, user admin, password in Secret monitoring/grafana)"
  value       = "kubectl -n monitoring port-forward svc/grafana 3000:80"
}

output "cluster_secret_store_name" {
  description = "ClusterSecretStore name for ExternalSecret resources (k8s/addons/secret-store)"
  value       = "aws-secrets-manager"
}

output "aws_lb_controller_role_arn" {
  description = "IAM role of AWS Load Balancer Controller"
  value       = module.aws_lb_controller_pod_identity.iam_role_arn
}

output "external_secrets_role_arn" {
  description = "IAM role of External Secrets Operator"
  value       = module.external_secrets_pod_identity.iam_role_arn
}

output "grafana_role_arn" {
  description = "IAM role of Grafana (CloudWatch read-only)"
  value       = module.grafana_pod_identity.iam_role_arn
}
