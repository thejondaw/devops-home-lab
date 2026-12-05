provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "devops-lab"
      Environment = var.environment
      Component   = "monitoring"
      ManagedBy   = "terraform"
    }
  }
}
