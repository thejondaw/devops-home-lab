output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "subnet_ids" {
  description = "Subnet IDs per tier (one per AZ): public, app, database"
  value = {
    public   = [for az in var.vpc_configuration.azs : aws_subnet.public[az].id]
    app      = [for az in var.vpc_configuration.azs : aws_subnet.app[az].id]
    database = [for az in var.vpc_configuration.azs : aws_subnet.database[az].id]
  }
}

output "subnet_cidrs" {
  description = "Subnet CIDRs per tier: public, app, database - NetworkPolicy ipBlocks"
  value = {
    public   = [for az in var.vpc_configuration.azs : aws_subnet.public[az].cidr_block]
    app      = [for az in var.vpc_configuration.azs : aws_subnet.app[az].cidr_block]
    database = [for az in var.vpc_configuration.azs : aws_subnet.database[az].cidr_block]
  }
}

output "nat_public_ip" {
  description = "Static egress IP of private subnets"
  value       = aws_eip.nat.public_ip
}
