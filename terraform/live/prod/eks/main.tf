locals {
  name = "devops-home-lab-${var.environment}"

  global  = data.terraform_remote_state.global.outputs
  network = data.terraform_remote_state.network.outputs
}

data "terraform_remote_state" "global" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "global/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/network.tfstate"
    region = var.region
  }
}

module "eks" {
  source = "../../../modules/eks"

  cluster_name      = local.name
  eks_configuration = var.eks_configuration
  # CI role + people from ADMIN_PRINCIPAL_ARNS
  admin_principal_arns = distinct(concat([local.global.github_actions_role_arn], var.admin_principal_arns))

  cluster_subnet_ids = local.network.subnet_ids.app
  node_subnet_ids    = local.network.subnet_ids.app
}
