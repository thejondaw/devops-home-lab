include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "global" {
  config_path = "../../global"

  mock_outputs = {
    ci_role_arns = {
      apply = "arn:aws:iam::123456789012:role/mock-apply"
      plan  = "arn:aws:iam::123456789012:role/mock-plan"
    }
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
  ci_apply_role_arn = dependency.global.outputs.ci_role_arns.apply
  ci_plan_role_arn  = dependency.global.outputs.ci_role_arns.plan
  subnet_ids        = dependency.network.outputs.subnet_ids.app
}
