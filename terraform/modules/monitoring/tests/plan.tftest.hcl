# Tests - Monitoring module (mocked AWS, "terraform test" in modules/monitoring)

mock_provider "aws" {}

variables {
  name          = "devops-home-lab-prod"
  sns_topic_arn = "arn:aws:sns:us-east-2:123456789012:devops-home-lab-alerts"
  cluster_name  = "devops-home-lab-prod"
  db_identifier = "devops-home-lab-prod-db"
  alb = {
    arn_suffix              = "app/devops-home-lab-prod-alb/1"
    target_group_arn_suffix = "targetgroup/devops-home-lab-prod-tg/2"
  }
}

run "defaults" {
  command = plan

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.this) == 13
    error_message = "Expected 13 alarms."
  }

  # Falco JSON alerts ONLY - info lines & app logs NOT counted (checked with aws logs test-metric-filter)
  assert {
    condition     = aws_cloudwatch_log_metric_filter.falco.log_group_name == "/aws/containerinsights/devops-home-lab-prod/application" && strcontains(aws_cloudwatch_log_metric_filter.falco.pattern, "container_name = \"falco\"")
    error_message = "Falco filter must read Container Insights application logs of falco container."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.this["runtime-falco-alert"].metric_name == aws_cloudwatch_log_metric_filter.falco.metric_transformation[0].name && aws_cloudwatch_metric_alarm.this["runtime-falco-alert"].namespace == aws_cloudwatch_log_metric_filter.falco.metric_transformation[0].namespace
    error_message = "Falco alarm must watch metric from Falco filter."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.this["app-high-latency"].extended_statistic == "p95" && aws_cloudwatch_metric_alarm.this["app-high-latency"].statistic == null
    error_message = "Latency alarm must use p95 only."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.this["db-low-storage"].threshold == 2147483648
    error_message = "Storage threshold must be converted to bytes."
  }

  assert {
    condition     = alltrue([for alarm in aws_cloudwatch_metric_alarm.this : contains(alarm.alarm_actions, var.sns_topic_arn) && contains(alarm.ok_actions, var.sns_topic_arn)])
    error_message = "Every alarm must notify on alarm & recovery."
  }
}

run "override" {
  command = plan

  variables {
    thresholds = {
      db_max_connections = 50
    }
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.this["db-many-connections"].threshold == 50 && aws_cloudwatch_metric_alarm.this["db-high-cpu"].threshold == 80
    error_message = "Override must apply, other thresholds must keep defaults."
  }
}
