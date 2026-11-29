# Output - DB - Identifier
output "db_identifier" {
  description = "RDS instance identifier (CloudWatch metrics dimension)"
  value       = module.database.db_identifier
}

# Output - DB - Endpoint
output "db_endpoint" {
  description = "Database endpoint (host:port)"
  value       = module.database.db_endpoint
}

# Output - DB - Host
output "db_address" {
  description = "Database hostname"
  value       = module.database.db_address
}

# Output - DB - Port
output "db_port" {
  description = "Database port"
  value       = module.database.db_port
}

# Output - DB - Name
output "db_name" {
  description = "Database name"
  value       = module.database.db_name
}

# Output - DB - Secret ARN (Secrets Manager)
output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret with master user credentials"
  value       = module.database.db_secret_arn
}
