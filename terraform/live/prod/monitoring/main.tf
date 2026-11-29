locals {
  # Name prefix - All Resources
  name = "devops-pet-project-${var.environment}"

  # Outputs - Global, EKS, Database & Edge components
  global   = data.terraform_remote_state.global.outputs
  eks      = data.terraform_remote_state.eks.outputs
  database = data.terraform_remote_state.database.outputs
  edge     = data.terraform_remote_state.edge.outputs
}

# =================== REMOTE STATE =================== #

# Fetch - Global outputs (SNS topic)
data "terraform_remote_state" "global" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "global/terraform.tfstate"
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

# Fetch - Database outputs
data "terraform_remote_state" "database" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/database.tfstate"
    region = var.region
  }
}

# Fetch - Edge outputs (ALB)
data "terraform_remote_state" "edge" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/edge.tfstate"
    region = var.region
  }
}

# ==================== MONITORING ==================== #

# Alarms - Application, Kubernetes & Database -> SNS -> Email
module "monitoring" {
  source = "../../../modules/monitoring"

  name          = local.name
  sns_topic_arn = local.global.alerts_topic_arn

  cluster_name  = local.eks.cluster_name
  db_identifier = local.database.db_identifier
  alb = {
    arn_suffix              = local.edge.alb_arn_suffix
    target_group_arn_suffix = local.edge.target_group_arn_suffix
  }

  thresholds = var.thresholds
}
