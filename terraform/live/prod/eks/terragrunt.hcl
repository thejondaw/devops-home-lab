include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "global" {
  config_path = "../../global"

  mock_outputs = {
    github_actions_role_arn = "arn:aws:iam::123456789012:role/mock"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "network" {
  config_path = "../network"

  mock_outputs = {
    subnet_ids = { app = ["subnet-mock1", "subnet-mock2"] }
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

inputs = {
  github_actions_role_arn = dependency.global.outputs.github_actions_role_arn
  subnet_ids              = dependency.network.outputs.subnet_ids.app
}
