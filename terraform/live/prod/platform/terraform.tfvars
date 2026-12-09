# Public & free - NO pull secret
image_registry = "ghcr.io/thejondaw/devops-home-lab"

# Max total vCPU of Karpenter nodes - cost cap for HPA bursts
karpenter = {
  cpu_limit = 8
}

gitops = {
  repo_url        = "https://github.com/thejondaw/devops-home-lab.git"
  target_revision = "main"
  path            = "k8s/argocd/apps"
}
