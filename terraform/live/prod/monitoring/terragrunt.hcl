include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "global" {
  config_path = "../../global"

  mock_outputs = {
    alerts_topic_arn = "arn:aws:sns:us-east-2:123456789012:mock"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name = "mock"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "database" {
  config_path = "../database"

  mock_outputs = {
    db_identifier = "mock"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "edge" {
  config_path = "../edge"

  mock_outputs = {
    alb_arn_suffix          = "app/mock/0"
    target_group_arn_suffix = "targetgroup/mock/0"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

inputs = {
  sns_topic_arn = dependency.global.outputs.alerts_topic_arn
  cluster_name  = dependency.eks.outputs.cluster_name
  db_identifier = dependency.database.outputs.db_identifier
  alb = {
    arn_suffix              = dependency.edge.outputs.alb_arn_suffix
    target_group_arn_suffix = dependency.edge.outputs.target_group_arn_suffix
  }
}
