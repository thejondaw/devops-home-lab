# Output - Cluster - Name
output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

# Output - Cluster - Endpoint
output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = module.eks.cluster_endpoint
}

# Output - Cluster - Certificate Authority
output "cluster_certificate_authority_data" {
  description = "Base64 CA data for cluster authentication"
  value       = module.eks.cluster_certificate_authority_data
}

# Output - Cluster - Security Group
output "cluster_security_group_id" {
  description = "Security group attached to the cluster and managed nodes"
  value       = module.eks.cluster_security_group_id
}

# Output - kubectl - Config
output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}
