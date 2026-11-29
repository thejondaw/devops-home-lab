# Output - DB - Identifier
output "db_identifier" {
  description = "RDS instance identifier (CloudWatch metrics dimension)"
  value       = aws_db_instance.postgresql.identifier
}

# Output - DB - Endpoint
output "db_endpoint" {
  description = "Database endpoint (host:port)"
  value       = aws_db_instance.postgresql.endpoint
}

# Output - DB - Host
output "db_address" {
  description = "Database hostname"
  value       = aws_db_instance.postgresql.address
}

# Output - DB - Port
output "db_port" {
  description = "Database port"
  value       = aws_db_instance.postgresql.port
}

# Output - DB - Name
output "db_name" {
  description = "Database name"
  value       = aws_db_instance.postgresql.db_name
}

# Output - DB - Secret ARN (Secrets Manager)
output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret with master user credentials"
  value       = aws_db_instance.postgresql.master_user_secret[0].secret_arn
}
