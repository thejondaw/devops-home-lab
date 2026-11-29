# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "alexsuff"

# Set - EKS Cluster - Configuration
eks_configuration = {
  version        = "1.36"
  min_size       = 2
  max_size       = 3
  instance_types = ["t3.medium", "t3a.medium"] # Spot - more capacity pools across 2 AZs
  disk_size      = 20
}

# Set - Cluster Admins (e.g. "arn:aws:iam::<account-id>:user/<name>")
# GitHub Actions role is added automatically. Add your IAM user/role to use kubectl or "make apply" locally
admin_principal_arns = []
