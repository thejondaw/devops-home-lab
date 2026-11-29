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

# ====================== EDGE ======================== #

# Edge - CloudFront (HTTPS) -> ALB (CloudFront only) -> Target Group (pods)
module "edge" {
  source = "../../../modules/edge"

  name                      = local.name
  vpc_id                    = local.network.vpc_id
  public_subnet_ids         = local.network.subnet_ids.public
  backend_security_group_id = local.eks.cluster_security_group_id

  target                   = var.target
  cloudfront_configuration = var.cloudfront_configuration
}
