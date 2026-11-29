# S3 Bucket - Backend
terraform {
  backend "s3" {
    bucket       = "alexsuff"
    key          = "prod/platform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
