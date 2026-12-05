provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "devops-home-lab"
      Environment = "global"
      Component   = "global"
      ManagedBy   = "terraform"
    }
  }
}
