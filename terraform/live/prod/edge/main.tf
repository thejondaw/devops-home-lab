module "edge" {
  source = "../../../modules/edge"

  name                      = "devops-home-lab-${var.environment}"
  vpc_id                    = var.vpc_id
  public_subnet_ids         = var.public_subnet_ids
  backend_security_group_id = var.cluster_security_group_id

  target                   = var.target
  cloudfront_configuration = var.cloudfront_configuration
}
