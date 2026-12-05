locals {
  name = "devops-home-lab-${var.environment}"

  network  = data.terraform_remote_state.network.outputs
  eks      = data.terraform_remote_state.eks.outputs
  database = data.terraform_remote_state.database.outputs
  edge     = data.terraform_remote_state.edge.outputs
}

data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/network.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "eks" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/eks.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "database" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/database.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "edge" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/edge.tfstate"
    region = var.region
  }
}

data "aws_caller_identity" "current" {}

module "platform" {
  source = "../../../modules/platform"

  name         = local.name
  region       = var.region
  cluster_name = local.eks.cluster_name
  vpc_id       = local.network.vpc_id

  # RDS master secret + ALL "<environment>/*" secrets
  secrets_manager_arns = [
    local.database.db_secret_arn,
    "arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:${var.environment}/*"
  ]

  # Infrastructure data for apps - NO hardcoded hosts in Git
  gitops = var.gitops
  apps_values = {
    environment = var.environment
    images = {
      api = "${var.image_registry}/api"
      web = "${var.image_registry}/web"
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
