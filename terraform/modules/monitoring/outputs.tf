# Output - Alarms - Names
output "alarm_names" {
  description = "Names of created CloudWatch alarms"
  value       = [for alarm in aws_cloudwatch_metric_alarm.this : alarm.alarm_name]
}
