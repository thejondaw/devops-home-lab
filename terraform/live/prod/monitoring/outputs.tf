output "alarm_names" {
  description = "Names of created CloudWatch alarms"
  value       = module.monitoring.alarm_names
}
