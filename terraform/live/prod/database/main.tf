module "database" {
  source = "../../../modules/database"

  name             = "devops-home-lab-${var.environment}"
  db_configuration = var.db_configuration

  vpc_id                     = var.vpc_id
  subnet_ids                 = var.subnet_ids
  allowed_security_group_ids = [var.cluster_security_group_id]
}
