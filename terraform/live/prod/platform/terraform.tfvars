# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "devops-lab-tfstate-544910c4"

# Set - Image Registry - GitHub Container Registry (public, free) - CI publishes images here
image_registry = "ghcr.io/thejondaw/devops-lab"

# Set - GitOps - ArgoCD App of Apps source
gitops = {
  repo_url        = "https://github.com/thejondaw/devops-lab.git"
  target_revision = "main"
  path            = "k8s/argocd/apps"
}
