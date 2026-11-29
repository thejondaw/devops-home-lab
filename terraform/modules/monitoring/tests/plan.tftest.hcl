# Tests - Monitoring module (mocked AWS, "terraform test" in modules/monitoring)

mock_provider "aws" {}

variables {
  name          = "devops-pet-project-prod"
  sns_topic_arn = "arn:aws:sns:us-east-2:123456789012:devops-pet-project-alerts"
  cluster_name  = "devops-pet-project-prod"
  db_identifier = "devops-pet-project-prod-db"
  alb = {
    arn_suffix              = "app/devops-pet-project-prod-alb/1"
    target_group_arn_suffix = "targetgroup/devops-pet-project-prod-tg/2"
  }
}

# Test - All alarms with default thresholds
run "defaults" {
  command = plan

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.this) == 12
    error_message = "Expected 12 alarms."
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

# Test - Override one threshold, others keep defaults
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
