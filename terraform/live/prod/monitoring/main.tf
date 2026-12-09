module "monitoring" {
  source = "../../../modules/monitoring"

  name          = "devops-home-lab-${var.environment}"
  sns_topic_arn = var.sns_topic_arn

  cluster_name  = var.cluster_name
  db_identifier = var.db_identifier
  alb           = var.alb

  thresholds = var.thresholds
}
