provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "devops-home-lab"
      Environment = var.environment
      Component   = "network"
      ManagedBy   = "terraform"
    }
  }
}
