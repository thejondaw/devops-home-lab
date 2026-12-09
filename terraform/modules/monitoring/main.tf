locals {
  t = var.thresholds

  security_namespace = "DevopsHomeLab/Security"
  falco_log_group    = "/aws/containerinsights/${var.cluster_name}/application"

  alb_dimensions = {
    LoadBalancer = var.alb.arn_suffix
    TargetGroup  = var.alb.target_group_arn_suffix
  }
  cluster_dimensions = {
    ClusterName = var.cluster_name
  }
  db_dimensions = {
    DBInstanceIdentifier = var.db_identifier
  }

  # One entry = one alarm. missing: "breaching" = no data is problem, "notBreaching" = no traffic
  alarms = {

    # ================== APPLICATION ================== #

    "app-no-healthy-targets" = {
      description = "Site is DOWN - no healthy web pods behind ALB"
      namespace   = "AWS/ApplicationELB"
      metric      = "HealthyHostCount"
      statistic   = "Minimum"
      dimensions  = local.alb_dimensions
      operator    = "LessThanThreshold"
      threshold   = 1
      period      = 60
      periods     = 2
      missing     = "breaching"
    }
    "app-5xx-errors" = {
      description = "Application returns 5xx (web -> api -> database chain is failing)"
      namespace   = "AWS/ApplicationELB"
      metric      = "HTTPCode_Target_5XX_Count"
      statistic   = "Sum"
      dimensions  = local.alb_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = local.t.app_5xx_per_5min
      period      = 300
      periods     = 1
      missing     = "notBreaching"
    }
    "alb-5xx-errors" = {
      description = "ALB returns 5xx (502/503/504) - targets unreachable or timing out"
      namespace   = "AWS/ApplicationELB"
      metric      = "HTTPCode_ELB_5XX_Count"
      statistic   = "Sum"
      dimensions  = { LoadBalancer = var.alb.arn_suffix }
      operator    = "GreaterThanThreshold"
      threshold   = local.t.alb_5xx_per_5min
      period      = 300
      periods     = 1
      missing     = "notBreaching"
    }
    "app-high-latency" = {
      description = "Slow responses - p95 latency above ${local.t.app_latency_p95_sec}s"
      namespace   = "AWS/ApplicationELB"
      metric      = "TargetResponseTime"
      extended    = "p95"
      dimensions  = local.alb_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = local.t.app_latency_p95_sec
      period      = 60
      periods     = 5
      missing     = "notBreaching"
    }

    # =================== KUBERNETES ================== #

    "app-pods-not-running" = {
      description = "Less than ${local.t.app_min_running_pods} running pods in namespace ${var.app_namespace}"
      namespace   = "ContainerInsights"
      metric      = "namespace_number_of_running_pods"
      statistic   = "Minimum"
      dimensions  = merge(local.cluster_dimensions, { Namespace = var.app_namespace })
      operator    = "LessThanThreshold"
      threshold   = local.t.app_min_running_pods
      period      = 300
      periods     = 2
      missing     = "breaching"
    }
    "nodes-failed" = {
      description = "EKS has failed (NotReady) nodes"
      namespace   = "ContainerInsights"
      metric      = "cluster_failed_node_count"
      statistic   = "Maximum"
      dimensions  = local.cluster_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = 0
      period      = 300
      periods     = 2
      missing     = "notBreaching"
    }
    "nodes-high-cpu" = {
      description = "EKS nodes CPU above ${local.t.node_cpu_percent}% - scale up node group"
      namespace   = "ContainerInsights"
      metric      = "node_cpu_utilization"
      statistic   = "Average"
      dimensions  = local.cluster_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = local.t.node_cpu_percent
      period      = 300
      periods     = 3
      missing     = "notBreaching"
    }
    "nodes-high-memory" = {
      description = "EKS nodes memory above ${local.t.node_memory_percent}% - pods may be evicted"
      namespace   = "ContainerInsights"
      metric      = "node_memory_utilization"
      statistic   = "Average"
      dimensions  = local.cluster_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = local.t.node_memory_percent
      period      = 300
      periods     = 3
      missing     = "notBreaching"
    }

    # ==================== DATABASE =================== #

    "db-high-cpu" = {
      description = "RDS CPU above ${local.t.db_cpu_percent}%"
      namespace   = "AWS/RDS"
      metric      = "CPUUtilization"
      statistic   = "Average"
      dimensions  = local.db_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = local.t.db_cpu_percent
      period      = 300
      periods     = 3
      missing     = "notBreaching"
    }
    "db-low-storage" = {
      description = "RDS free storage below ${local.t.db_free_storage_gb} GB"
      namespace   = "AWS/RDS"
      metric      = "FreeStorageSpace"
      statistic   = "Minimum"
      dimensions  = local.db_dimensions
      operator    = "LessThanThreshold"
      threshold   = local.t.db_free_storage_gb * 1024 * 1024 * 1024
      period      = 300
      periods     = 1
      missing     = "notBreaching"
    }
    "db-low-memory" = {
      description = "RDS freeable memory below ${local.t.db_free_memory_mb} MB"
      namespace   = "AWS/RDS"
      metric      = "FreeableMemory"
      statistic   = "Minimum"
      dimensions  = local.db_dimensions
      operator    = "LessThanThreshold"
      threshold   = local.t.db_free_memory_mb * 1024 * 1024
      period      = 300
      periods     = 3
      missing     = "notBreaching"
    }
    # ==================== SECURITY ==================== #

    "runtime-falco-alert" = {
      description = "Falco detected suspicious activity - Logs Insights on ${local.falco_log_group}: filter kubernetes.container_name = 'falco'"
      namespace   = local.security_namespace
      metric      = "FalcoAlerts"
      statistic   = "Sum"
      dimensions  = {}
      operator    = "GreaterThanThreshold"
      threshold   = 0
      period      = 300
      periods     = 1
      missing     = "notBreaching"
    }
    "db-many-connections" = {
      description = "RDS connections above ${local.t.db_max_connections} (API opens new pool per request)"
      namespace   = "AWS/RDS"
      metric      = "DatabaseConnections"
      statistic   = "Maximum"
      dimensions  = local.db_dimensions
      operator    = "GreaterThanThreshold"
      threshold   = local.t.db_max_connections
      period      = 300
      periods     = 1
      missing     = "notBreaching"
    }
  }
}

# ================ FALCO -> METRIC ================== #

# Falco alert = JSON line with output_fields. Startup & info lines have none. Merged (log_processed) or raw (log) - both match
resource "aws_cloudwatch_log_metric_filter" "falco" {
  name           = "${var.name}-falco-alerts"
  log_group_name = local.falco_log_group
  pattern        = "{ $.kubernetes.container_name = \"falco\" && ($.log = \"*output_fields*\" || $.log_processed.rule = \"*\") }"

  metric_transformation {
    name          = "FalcoAlerts"
    namespace     = local.security_namespace
    value         = "1"
    default_value = "0"
  }
}

# ================ CLOUDWATCH ALARMS ================= #

# Notify on problem & recovery
resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarms

  alarm_name        = "${var.name}-${each.key}"
  alarm_description = each.value.description

  namespace          = each.value.namespace
  metric_name        = each.value.metric
  dimensions         = each.value.dimensions
  statistic          = lookup(each.value, "extended", null) == null ? each.value.statistic : null
  extended_statistic = lookup(each.value, "extended", null)

  comparison_operator = each.value.operator
  threshold           = each.value.threshold
  period              = each.value.period
  evaluation_periods  = each.value.periods
  datapoints_to_alarm = each.value.periods
  treat_missing_data  = each.value.missing

  alarm_actions = [var.sns_topic_arn]
  ok_actions    = [var.sns_topic_arn]
}
