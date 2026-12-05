region = "us-east-2"

environment = "prod"

# Public & free - NO pull secret
image_registry = "ghcr.io/thejondaw/devops-home-lab"

gitops = {
  repo_url        = "https://github.com/thejondaw/devops-home-lab.git"
  target_revision = "main"
  path            = "k8s/argocd/apps"
}
