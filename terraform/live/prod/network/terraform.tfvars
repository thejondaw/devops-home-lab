# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - VPC & Subnets - Configuration (one subnet per tier in each AZ)
vpc_configuration = {
  cidr = "10.0.0.0/16"
  azs  = ["us-east-2a", "us-east-2b"]
  subnets = {
    public   = ["10.0.1.0/24", "10.0.2.0/24"]   # ALB, NAT
    app      = ["10.0.16.0/20", "10.0.32.0/20"] # EKS nodes & pods (/20 - prefix delegation needs room)
    database = ["10.0.101.0/24", "10.0.102.0/24"]
  }
}
