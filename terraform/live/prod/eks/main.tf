module "eks" {
  source = "../../../modules/eks"

  cluster_name      = "devops-home-lab-${var.environment}"
  eks_configuration = var.eks_configuration
  # CI role + people from ADMIN_PRINCIPAL_ARNS
  admin_principal_arns = distinct(concat([var.github_actions_role_arn], var.admin_principal_arns))

  cluster_subnet_ids = var.subnet_ids
  node_subnet_ids    = var.subnet_ids
}
