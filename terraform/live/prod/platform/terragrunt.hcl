include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "network" {
  config_path = "../network"

  mock_outputs = {
    vpc_id       = "vpc-mock"
    subnet_ids   = { app = ["subnet-mock1", "subnet-mock2"] }
    subnet_cidrs = { public = ["10.0.0.0/24"], database = ["10.0.20.0/24"] }
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name              = "mock"
    cluster_endpoint          = "https://mock.eks.amazonaws.com"
    cluster_security_group_id = "sg-mock"
    # Self-signed dummy (CN=mock, public cert only) - kubectl provider parses PEM even on plan
    cluster_certificate_authority_data = "LS0tLS1CRUdJTiBDRVJUSUZJQ0FURS0tLS0tCk1JSUJkRENDQVJ1Z0F3SUJBZ0lVZE15R2tLMVVCOEZqK3psZ2pnSmxEWGovV01Vd0NnWUlLb1pJemowRUF3SXcKRHpFTk1Bc0dBMVVFQXd3RWJXOWphekFnRncweU5qRXlNRGt4TURNM01EUmFHQTh5TVRJMk1URXhOVEV3TXpjdwpORm93RHpFTk1Bc0dBMVVFQXd3RWJXOWphekJaTUJNR0J5cUdTTTQ5QWdFR0NDcUdTTTQ5QXdFSEEwSUFCS2FCCjk0R0MwZ2hHcndWT0xaTXNTeE9TUFQyNE5MaC80bEhtTW1laDBkcUhVWCtpakQzMDFoNCtSbzRPUGZXUHlEcjUKaG1pWWZHSWRVeFh6SkdQN2EyMmpVekJSTUIwR0ExVWREZ1FXQkJUdjJMajFwcjF4ZWN1aExDMm1QQklCWERzbwppakFmQmdOVkhTTUVHREFXZ0JUdjJMajFwcjF4ZWN1aExDMm1QQklCWERzb2lqQVBCZ05WSFJNQkFmOEVCVEFECkFRSC9NQW9HQ0NxR1NNNDlCQU1DQTBjQU1FUUNJSFlzTlpnanFrWFc0djZlNjd5emZtZmpiM1RZOWQ5Z092NmgKWU1Salh6U3RBaUJyN2dlWGtBdE5SNzdWV3pKS1Z6dVkvSXJxZGpKdE9VeHpDVnRhSUthbnZ3PT0KLS0tLS1FTkQgQ0VSVElGSUNBVEUtLS0tLQo="
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "database" {
  config_path = "../database"

  mock_outputs = {
    db_address    = "mock.rds.amazonaws.com"
    db_port       = 5432
    db_name       = "mock"
    db_secret_arn = "arn:aws:secretsmanager:us-east-2:123456789012:secret:mock"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

dependency "edge" {
  config_path = "../edge"

  mock_outputs = {
    url              = "https://mock.cloudfront.net"
    target_group_arn = "arn:aws:elasticloadbalancing:us-east-2:123456789012:targetgroup/mock/0"
  }
  mock_outputs_allowed_terraform_commands = include.root.locals.mock_commands
}

inputs = {
  # ONE ArgoCD values file for AWS & local k3d
  argocd_values = file("${get_repo_root()}/k8s/argocd/values.yaml")

  vpc_id = dependency.network.outputs.vpc_id

  # Karpenter nodes - same subnets & SG as managed nodes
  app_subnet_ids            = dependency.network.outputs.subnet_ids.app
  public_subnet_cidrs       = dependency.network.outputs.subnet_cidrs.public
  database_subnet_cidrs     = dependency.network.outputs.subnet_cidrs.database
  cluster_security_group_id = dependency.eks.outputs.cluster_security_group_id

  cluster = {
    name                  = dependency.eks.outputs.cluster_name
    endpoint              = dependency.eks.outputs.cluster_endpoint
    certificate_authority = dependency.eks.outputs.cluster_certificate_authority_data
  }

  database = {
    host       = dependency.database.outputs.db_address
    port       = dependency.database.outputs.db_port
    name       = dependency.database.outputs.db_name
    secret_arn = dependency.database.outputs.db_secret_arn
  }

  app_url          = dependency.edge.outputs.url
  target_group_arn = dependency.edge.outputs.target_group_arn
}
