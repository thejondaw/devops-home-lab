output "url" {
  description = "Public HTTPS URL of the application"
  value       = var.app_url
}

output "argocd_access" {
  description = "Command to open ArgoCD UI (https://localhost:8080)"
  value       = module.platform.argocd_access
}

output "grafana_access" {
  description = "Command to open Grafana (http://localhost:3000, user admin, password in Secret monitoring/grafana)"
  value       = module.platform.grafana_access
}

output "cluster_secret_store_name" {
  description = "ClusterSecretStore name for ExternalSecret resources"
  value       = module.platform.cluster_secret_store_name
}
