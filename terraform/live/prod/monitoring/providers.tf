# Provider - AWS
provider "aws" {
  region = var.region

  # Tags - All Resources
  default_tags {
    tags = {
      Project     = "devops-pet-project"
      Environment = var.environment
      Component   = "monitoring"
      ManagedBy   = "terraform"
    }
  }
}
