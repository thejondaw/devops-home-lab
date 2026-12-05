provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "devops-lab"
      Environment = "global"
      Component   = "global"
      ManagedBy   = "terraform"
    }
  }
}
