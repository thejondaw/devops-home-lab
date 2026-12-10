data "aws_caller_identity" "current" {}

locals {
  repo = trimsuffix(trimprefix(var.gitops.repo_url, "https://github.com/"), ".git") # <owner>/<repo>
}

module "platform" {
  source = "../../../modules/platform"

  name          = "devops-home-lab-${var.environment}"
  argocd_values = var.argocd_values
  region        = var.region
  cluster_name  = var.cluster.name
  vpc_id        = var.vpc_id

  karpenter = merge(var.karpenter, {
    subnet_ids        = var.app_subnet_ids
    security_group_id = var.cluster_security_group_id
  })

  # RDS master secret + ALL "<environment>/*" secrets
  secrets_manager_arns = [
    var.database.secret_arn,
    "arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:${var.environment}/*"
  ]

  # ONLY release/hotfix builds reach prod - reviewed rc images, NOT dev-* from develop
  image_signing = {
    namespace      = "app"
    images         = "${var.image_registry}/*"
    signer_subject = "^https://github\\.com/${replace(local.repo, ".", "\\.")}/\\.github/workflows/_app\\.yaml@refs/heads/(release|hotfix)/.+$"
  }

  # Infrastructure data for apps - NO hardcoded hosts in Git
  gitops = var.gitops
  apps_values = {
    environment = var.environment
    images = {
      api = "${var.image_registry}/api"
      web = "${var.image_registry}/web"
    }
    web = {
      targetGroupArn = var.target_group_arn
    }
    networkPolicy = {
      albCidrs      = var.public_subnet_cidrs
      databaseCidrs = var.database_subnet_cidrs
    }
    database = {
      host      = var.database.host
      port      = var.database.port
      name      = var.database.name
      secretArn = var.database.secret_arn
    }
  }
}
