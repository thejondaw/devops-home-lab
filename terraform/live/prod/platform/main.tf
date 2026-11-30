locals {
  # Name prefix - All Resources
  name = "devops-lab-${var.environment}"

  # Outputs - Global, Network, EKS, Database & Edge components
  global   = data.terraform_remote_state.global.outputs
  network  = data.terraform_remote_state.network.outputs
  eks      = data.terraform_remote_state.eks.outputs
  database = data.terraform_remote_state.database.outputs
  edge     = data.terraform_remote_state.edge.outputs
}

# =================== REMOTE STATE =================== #

# Fetch - Global outputs (ECR repositories)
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

# Fetch - EKS outputs
data "terraform_remote_state" "eks" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/eks.tfstate"
    region = var.region
  }
}

# Fetch - Database outputs
data "terraform_remote_state" "database" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/database.tfstate"
    region = var.region
  }
}

# Fetch - Edge outputs (ALB target group)
data "terraform_remote_state" "edge" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/edge.tfstate"
    region = var.region
  }
}

# Fetch - Account ID
data "aws_caller_identity" "current" {}

# ==================== PLATFORM ====================== #

# Platform - ArgoCD, AWS Load Balancer Controller, External Secrets
module "platform" {
  source = "../../../modules/platform"

  name         = local.name
  region       = var.region
  cluster_name = local.eks.cluster_name
  vpc_id       = local.network.vpc_id

  # Secrets - RDS master secret & all secrets with "<environment>/" prefix
  secrets_manager_arns = [
    local.database.db_secret_arn,
    "arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:${var.environment}/*"
  ]

  # GitOps - App of Apps gets infrastructure data from Terraform (no hardcoded hosts in git)
  gitops = var.gitops
  apps_values = {
    environment = var.environment
    images = {
      api = local.global.ecr_repository_urls["devops-lab/api"]
      web = local.global.ecr_repository_urls["devops-lab/web"]
    }
    web = {
      targetGroupArn = local.edge.target_group_arn
    }
    database = {
      host      = local.database.db_address
      port      = local.database.db_port
      name      = local.database.db_name
      secretArn = local.database.db_secret_arn
    }
  }
}
