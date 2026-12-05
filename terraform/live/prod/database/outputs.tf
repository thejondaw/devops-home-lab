output "db_identifier" {
  description = "RDS instance identifier (CloudWatch metrics dimension)"
  value       = module.database.db_identifier
}

output "db_endpoint" {
  description = "Database endpoint (host:port)"
  value       = module.database.db_endpoint
}

output "db_address" {
  description = "Database hostname"
  value       = module.database.db_address
}

output "db_port" {
  description = "Database port"
  value       = module.database.db_port
}

output "db_name" {
  description = "Database name"
  value       = module.database.db_name
}

output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret with master user credentials"
  value       = module.database.db_secret_arn
}
