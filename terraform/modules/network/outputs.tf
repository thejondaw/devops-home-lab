# Output - VPC - ID
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

# Output - VPC - CIDR Block
output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

# Output - Subnets - IDs
output "subnet_ids" {
  description = "Subnet IDs per tier (one per AZ): public, app, database"
  value = {
    public   = [for az in var.vpc_configuration.azs : aws_subnet.public[az].id]
    app      = [for az in var.vpc_configuration.azs : aws_subnet.app[az].id]
    database = [for az in var.vpc_configuration.azs : aws_subnet.database[az].id]
  }
}

# Output - NAT - Public IP
output "nat_public_ip" {
  description = "Static egress IP of private subnets"
  value       = aws_eip.nat.public_ip
}
