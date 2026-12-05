terraform {
  # Bucket NOT in Git - init -backend-config (make bootstrap)
  backend "s3" {
    key          = "prod/monitoring.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
