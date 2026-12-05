locals {
  name = "devops-home-lab-${var.environment}"

  network = data.terraform_remote_state.network.outputs
  eks     = data.terraform_remote_state.eks.outputs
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

module "database" {
  source = "../../../modules/database"

  name             = local.name
  db_configuration = var.db_configuration

  vpc_id                     = local.network.vpc_id
  subnet_ids                 = local.network.subnet_ids.database
  allowed_security_group_ids = [local.eks.cluster_security_group_id]
}
