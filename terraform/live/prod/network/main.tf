locals {
  name = "devops-lab-${var.environment}"
}

module "network" {
  source = "../../../modules/network"

  name              = local.name
  vpc_configuration = var.vpc_configuration
}
