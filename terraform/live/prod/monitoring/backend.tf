# S3 Bucket - Backend
terraform {
  backend "s3" {
    bucket       = "alexsuff"
    key          = "prod/monitoring.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
