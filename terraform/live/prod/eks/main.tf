module "eks" {
  source = "../../../modules/eks"

  cluster_name      = "devops-home-lab-${var.environment}"
  eks_configuration = var.eks_configuration
  # CI apply role + people from ADMIN_PRINCIPAL_ARNS
  admin_principal_arns  = distinct(concat([var.ci_apply_role_arn], var.admin_principal_arns))
  viewer_principal_arns = [var.ci_plan_role_arn]

  cluster_subnet_ids = var.subnet_ids
  node_subnet_ids    = var.subnet_ids
}
