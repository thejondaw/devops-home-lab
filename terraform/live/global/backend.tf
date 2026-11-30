# S3 Bucket - Backend
terraform {
  # bucket - not in Git: terraform init -backend-config="bucket=<name>" (make bootstrap / TF_STATE_BUCKET variable)
  backend "s3" {
    key          = "global/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
