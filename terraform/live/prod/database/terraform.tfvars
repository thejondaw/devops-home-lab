# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "devops-lab-tfstate-544910c4"

# Set - Database - Configuration
db_configuration = {
  name     = "devopsdb"
  username = "jondaw"
  port     = 5432
}
