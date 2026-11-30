# S3 Bucket - Backend
terraform {
  backend "s3" {
    bucket       = "devops-lab-tfstate-544910c4"
    key          = "prod/eks.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
