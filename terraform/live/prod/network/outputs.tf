# Output - VPC - ID
output "vpc_id" {
  description = "ID of the VPC"
  value       = module.network.vpc_id
}

# Output - VPC - CIDR Block
output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = module.network.vpc_cidr_block
}

# Output - Subnets - IDs
output "subnet_ids" {
  description = "Subnet IDs per tier (one per AZ): public, app, database"
  value       = module.network.subnet_ids
}

# Output - NAT - Public IP
output "nat_public_ip" {
  description = "Static egress IP of private subnets"
  value       = module.network.nat_public_ip
}
