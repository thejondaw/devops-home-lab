locals {
  # Name prefix - All Resources
  name = "devops-pet-project-${var.environment}"

  # Outputs - Network & EKS components
  network = data.terraform_remote_state.network.outputs
  eks     = data.terraform_remote_state.eks.outputs
}

# =================== REMOTE STATE =================== #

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

# ==================== DATABASE ====================== #

# Database - RDS PostgreSQL (access from EKS only)
module "database" {
  source = "../../../modules/database"

  name             = local.name
  db_configuration = var.db_configuration

  vpc_id                     = local.network.vpc_id
  subnet_ids                 = local.network.subnet_ids.database
  allowed_security_group_ids = [local.eks.cluster_security_group_id]
}
