include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "network" {
  config_path = "../network"

  mock_outputs = {
    vpc_id     = "vpc-mock"
    subnet_ids = { database = ["subnet-mock1", "subnet-mock2"] }
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_security_group_id = "sg-mock"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

inputs = {
  vpc_id                    = dependency.network.outputs.vpc_id
  subnet_ids                = dependency.network.outputs.subnet_ids.database
  cluster_security_group_id = dependency.eks.outputs.cluster_security_group_id
}
