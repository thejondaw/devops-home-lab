# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "devops-lab-tfstate-544910c4"

# Set - Alarm Thresholds (override module defaults if needed)
thresholds = {
  app_min_running_pods = 4 # 2 api + 2 web (replicaCount in Helm values)
  db_max_connections   = 80
}
