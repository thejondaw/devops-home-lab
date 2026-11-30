# ================ PARAMETER GROUP =================== #

# Parameter Group - PostgreSQL logging
resource "aws_db_parameter_group" "postgresql" {
  name   = "${var.name}-postgres-params"
  family = "postgres${split(".", var.db_configuration.engine_version)[0]}"

  # Log only schema changes ("all" also writes data & secrets into logs)
  parameter {
    name  = "log_statement"
    value = "ddl"
  }

  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }

  # SSL is not forced - test applications connect without TLS
  parameter {
    name  = "rds.force_ssl"
    value = "0"
  }
}

# ===================== LOGS ========================= #

# Log Groups - created before RDS exports logs (otherwise RDS creates them with infinite retention)
resource "aws_cloudwatch_log_group" "postgresql" {
  for_each = toset(["postgresql", "upgrade"])

  name              = "/aws/rds/instance/${var.name}-postgres/${each.key}"
  retention_in_days = 7
}

# ================== RDS INSTANCE ==================== #

# PostgreSQL Instance - Cost-effective settings
resource "aws_db_instance" "postgresql" {
  identifier = "${var.name}-postgres"

  # Engine configuration
  engine         = "postgres"
  engine_version = var.db_configuration.engine_version # Major only - minor is managed by auto upgrade
  instance_class = var.db_configuration.instance_class

  # Storage configuration
  allocated_storage = var.db_configuration.allocated_storage
  storage_type      = "gp3"
  storage_encrypted = true

  # Database settings
  db_name  = var.db_configuration.name
  username = var.db_configuration.username
  port     = var.db_configuration.port

  # Password - Generated & rotated by AWS, stored in Secrets Manager
  manage_master_user_password = true

  # Network configuration
  db_subnet_group_name   = aws_db_subnet_group.postgresql.name
  vpc_security_group_ids = [aws_security_group.postgresql.id]
  publicly_accessible    = false
  multi_az               = false

  # Backup settings
  backup_retention_period = var.db_configuration.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Version management
  auto_minor_version_upgrade  = true
  allow_major_version_upgrade = false

  # Protection settings
  deletion_protection      = var.db_configuration.deletion_protection
  skip_final_snapshot      = true
  delete_automated_backups = true

  # Parameters
  parameter_group_name = aws_db_parameter_group.postgresql.name

  # Logs - PostgreSQL & upgrade logs to CloudWatch (errors, slow queries, failed logins)
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]
  copy_tags_to_snapshot           = true

  depends_on = [aws_cloudwatch_log_group.postgresql]

  tags = {
    Name = "${var.name}-postgres"
  }
}

# =================== SUBNET GROUP =================== #

# Subnet Group - RDS networking
resource "aws_db_subnet_group" "postgresql" {
  name       = "${var.name}-postgres-subnet-group"
  subnet_ids = var.subnet_ids

  tags = {
    Name = "${var.name}-postgres-subnet-group"
  }
}

# ================= SECURITY GROUP =================== #

# Security Group - PostgreSQL access control
resource "aws_security_group" "postgresql" {
  name        = "${var.name}-postgres-sg"
  description = "Allow PostgreSQL access"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.name}-postgres-sg"
  }
}

# Ingress - PostgreSQL from allowed security groups only
resource "aws_vpc_security_group_ingress_rule" "postgresql" {
  for_each = toset(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.postgresql.id
  description                  = "PostgreSQL from ${each.value}"
  referenced_security_group_id = each.value
  from_port                    = var.db_configuration.port
  to_port                      = var.db_configuration.port
  ip_protocol                  = "tcp"
}
