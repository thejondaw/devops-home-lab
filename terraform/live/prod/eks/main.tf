locals {
  # Name prefix - All Resources
  name = "devops-pet-project-${var.environment}"

  # Outputs - Global & Network components
  global  = data.terraform_remote_state.global.outputs
  network = data.terraform_remote_state.network.outputs
}

# =================== REMOTE STATE =================== #

# Fetch - Global outputs (GitHub Actions role)
data "terraform_remote_state" "global" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "global/terraform.tfstate"
    region = var.region
  }
}

# Fetch - Network outputs
data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/network.tfstate"
    region = var.region
  }
}

# ===================== EKS ========================== #

# EKS - Cluster, Node Group, Add-ons
module "eks" {
  source = "../../../modules/eks"

  cluster_name      = local.name
  eks_configuration = var.eks_configuration
  # Admins - GitHub Actions (Terraform, deploy verification) & people from tfvars
  admin_principal_arns = distinct(concat([local.global.github_actions_role_arn], var.admin_principal_arns))

  # Control Plane & Nodes - Private app subnets in 2 AZs
  cluster_subnet_ids = local.network.subnet_ids.app
  node_subnet_ids    = local.network.subnet_ids.app
}
