locals {
  # Subnets - Map "AZ => CIDR" per tier (stable keys for for_each)
  public_subnets   = zipmap(var.vpc_configuration.azs, var.vpc_configuration.subnets.public)
  app_subnets      = zipmap(var.vpc_configuration.azs, var.vpc_configuration.subnets.app)
  database_subnets = zipmap(var.vpc_configuration.azs, var.vpc_configuration.subnets.database)
}

# VPC (Virtual Private Cloud)
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_configuration.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.name}-vpc"
  }
}

# Default Security Group - no rules: deny all (resources must use explicit security groups)
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.name}-default-deny-all"
  }
}

# ===================== SUBNETS ====================== #

# Public Subnets - ALB, NAT
resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value
  availability_zone       = each.key
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name}-public-${each.key}"
    Type = "public"
    Tier = "public"

    # Public LoadBalancers (AWS Load Balancer Controller)
    "kubernetes.io/role/elb" = "1"
  }
}

# Private Subnets - EKS nodes & pods
resource "aws_subnet" "app" {
  for_each = local.app_subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value
  availability_zone = each.key

  tags = {
    Name = "${var.name}-app-${each.key}"
    Type = "private"
    Tier = "app"

    # Internal LoadBalancers (AWS Load Balancer Controller)
    "kubernetes.io/role/internal-elb" = "1"
  }
}

# Private Subnets - Database
resource "aws_subnet" "database" {
  for_each = local.database_subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value
  availability_zone = each.key

  tags = {
    Name = "${var.name}-database-${each.key}"
    Type = "private"
    Tier = "database"
  }
}

# ========== INTERNET GATEWAY & ROUTE TABLE ========== #

# IGW (Internet Gateway)
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.name}-igw"
  }
}

# Route Table - Public Subnets -> IGW
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.name}-public-rt"
    Type = "public"
  }
}

# Association - Public Subnets - Route Table
resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ============ NAT INSTANCE & ROUTE TABLE ============ #

# Elastic IP - NAT Instance (static egress IP)
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.name}-nat-eip"
  }
}

# Route Table - Private Subnets (route to NAT is added by fck-nat)
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.name}-private-rt"
    Type = "private"
  }
}

# NAT Instance - fck-nat (~$3/month instead of ~$33 for NAT Gateway)
# One NAT for all AZs - cheaper, but egress depends on first AZ (cross-AZ traffic ~$0.01/GB)
module "fck_nat" {
  source  = "RaJiska/fck-nat/aws"
  version = "~> 1.6"

  name          = "${var.name}-nat"
  vpc_id        = aws_vpc.main.id
  subnet_id     = aws_subnet.public[var.vpc_configuration.azs[0]].id
  instance_type = var.nat_instance_type

  # HA mode - AutoScaling Group recreates instance on failure
  ha_mode            = true
  eip_allocation_ids = [aws_eip.nat.id]

  # Module's own security group (ingress from VPC, egress to internet) - NOT the VPC default SG, which denies all.
  # Without it the instance can't reach EC2 API to attach its ENI -> private route is blackholed, nodes can't join EKS
  use_default_security_group = true

  update_route_tables = true
  route_tables_ids = {
    private = aws_route_table.private.id
  }
}

# Association - App Subnets - Route Table
resource "aws_route_table_association" "app" {
  for_each = aws_subnet.app

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# Association - Database Subnets - Route Table
resource "aws_route_table_association" "database" {
  for_each = aws_subnet.database

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}
