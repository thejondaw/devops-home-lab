# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "devops-lab-tfstate-544910c4"

# Set - EKS Cluster - Configuration
eks_configuration = {
  version        = "1.36"
  min_size       = 2
  max_size       = 3
  instance_types = ["t3.medium", "t3a.medium"] # Spot - more capacity pools across 2 AZs
  disk_size      = 20
}

# Cluster Admins - not in Git (contain account ID): repository variable ADMIN_PRINCIPAL_ARNS
# -> TF_VAR_admin_principal_arns in Infrastructure workflow, e.g. ["arn:aws:iam::<account-id>:user/<name>"]
# GitHub Actions role is added automatically
