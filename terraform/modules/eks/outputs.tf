# Output - Cluster - Name
output "cluster_name" {
  description = "EKS cluster name"
  value       = aws_eks_cluster.this.name
}

# Output - Cluster - Endpoint
output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = aws_eks_cluster.this.endpoint
}

# Output - Cluster - Certificate Authority
output "cluster_certificate_authority_data" {
  description = "Base64 CA data for cluster authentication"
  value       = aws_eks_cluster.this.certificate_authority[0].data
}

# Output - Cluster - Security Group
output "cluster_security_group_id" {
  description = "Security group attached to the cluster and managed nodes"
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}
