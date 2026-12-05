output "url" {
  description = "Public HTTPS URL of the application"
  value       = local.edge.url
}

output "argocd_access" {
  description = "Command to open ArgoCD UI (https://localhost:8080)"
  value       = module.platform.argocd_access
}

output "cluster_secret_store_name" {
  description = "ClusterSecretStore name for ExternalSecret resources"
  value       = module.platform.cluster_secret_store_name
}
