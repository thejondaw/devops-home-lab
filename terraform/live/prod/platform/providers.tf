# Provider - AWS
provider "aws" {
  region = var.region

  # Tags - All Resources
  default_tags {
    tags = {
      Project     = "devops-pet-project"
      Environment = var.environment
      Component   = "platform"
      ManagedBy   = "terraform"
    }
  }
}

# Provider - Helm
provider "helm" {
  kubernetes = {
    host                   = local.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(local.eks.cluster_certificate_authority_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.eks.cluster_name, "--region", var.region]
    }
  }
}

# Provider - kubectl
provider "kubectl" {
  host                   = local.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(local.eks.cluster_certificate_authority_data)
  load_config_file       = false

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.eks.cluster_name, "--region", var.region]
  }
}
