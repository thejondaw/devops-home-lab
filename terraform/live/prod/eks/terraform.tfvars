region = "us-east-2"

environment = "prod"

eks_configuration = {
  version        = "1.36"
  min_size       = 2
  max_size       = 3
  instance_types = ["t3.medium", "t3a.medium"] # Spot - more capacity pools across 2 AZs
  disk_size      = 20
}

# Admins NOT in Git (account ID) - variable ADMIN_PRINCIPAL_ARNS, CI role added automatically
