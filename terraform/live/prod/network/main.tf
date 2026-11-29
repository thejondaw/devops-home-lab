locals {
  # Name prefix - All Resources
  name = "devops-pet-project-${var.environment}"
}

# Network - VPC, Subnets, IGW, NAT Instance
module "network" {
  source = "../../../modules/network"

  name              = local.name
  vpc_configuration = var.vpc_configuration
}
