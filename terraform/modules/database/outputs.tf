output "db_identifier" {
  description = "RDS instance identifier (CloudWatch metrics dimension)"
  value       = aws_db_instance.postgresql.identifier
}

output "db_endpoint" {
  description = "Database endpoint (host:port)"
  value       = aws_db_instance.postgresql.endpoint
}

output "db_address" {
  description = "Database hostname"
  value       = aws_db_instance.postgresql.address
}

output "db_port" {
  description = "Database port"
  value       = aws_db_instance.postgresql.port
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.postgresql.db_name
}

output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret with master user credentials"
  value       = aws_db_instance.postgresql.master_user_secret[0].secret_arn
}
