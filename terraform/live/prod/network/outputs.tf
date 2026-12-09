output "vpc_id" {
  description = "ID of the VPC"
  value       = module.network.vpc_id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = module.network.vpc_cidr_block
}

output "subnet_ids" {
  description = "Subnet IDs per tier (one per AZ): public, app, database"
  value       = module.network.subnet_ids
}

output "nat_public_ip" {
  description = "Static egress IP of private subnets"
  value       = module.network.nat_public_ip
}

output "subnet_cidrs" {
  description = "Subnet CIDRs per tier: public, app, database - NetworkPolicy ipBlocks (platform)"
  value       = module.network.subnet_cidrs
}
