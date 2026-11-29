# Variable - Name Prefix
variable "name" {
  description = "Name prefix for alarms (e.g. devops-pet-project-prod)"
  type        = string
}

# Variable - SNS Topic
variable "sns_topic_arn" {
  description = "SNS topic for alarm & recovery notifications"
  type        = string
}

# ===================== TARGETS ====================== #

# Variable - EKS Cluster
variable "cluster_name" {
  description = "EKS cluster name (Container Insights metrics)"
  type        = string
}

# Variable - Application Namespace
variable "app_namespace" {
  description = "Kubernetes namespace with application pods"
  type        = string
  default     = "app"
}

# Variable - RDS Instance
variable "db_identifier" {
  description = "RDS instance identifier"
  type        = string
}

# Variable - ALB & Target Group
variable "alb" {
  description = "ALB & target group ARN suffixes (CloudWatch dimensions)"
  type = object({
    arn_suffix              = string
    target_group_arn_suffix = string
  })
}

# =================== THRESHOLDS ===================== #

# Variable - Thresholds
variable "thresholds" {
  description = "Alarm thresholds"
  type = object({
    app_min_running_pods = optional(number, 4)   # 2 api + 2 web
    app_5xx_per_5min     = optional(number, 5)   # errors from application
    alb_5xx_per_5min     = optional(number, 5)   # 502/503/504 - no healthy targets
    app_latency_p95_sec  = optional(number, 3)   # target response time
    node_cpu_percent     = optional(number, 85)  # average across nodes
    node_memory_percent  = optional(number, 85)  # average across nodes
    db_cpu_percent       = optional(number, 80)  # RDS CPU
    db_free_storage_gb   = optional(number, 2)   # RDS free disk
    db_free_memory_mb    = optional(number, 100) # RDS free RAM (t4g.micro - 1 GB)
    db_max_connections   = optional(number, 80)  # t4g.micro max_connections ~ 100
  })
  default = {}
}
