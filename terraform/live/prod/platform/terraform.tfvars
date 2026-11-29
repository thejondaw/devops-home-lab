# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "alexsuff"

# Set - GitOps - ArgoCD App of Apps source
gitops = {
  repo_url        = "https://github.com/thejondaw/devops-pet-project.git"
  target_revision = "master"
  path            = "k8s/argocd/apps"
}
