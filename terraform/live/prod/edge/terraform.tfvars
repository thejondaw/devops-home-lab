# Set - AWS Region
region = "us-east-2"

# Set - Environment - Name
environment = "prod"

# Set - S3 Bucket - Terraform State (read outputs of other components)
state_bucket = "devops-lab-tfstate-544910c4"

# Set - Application behind ALB (web pods)
target = {
  port              = 4000
  health_check_path = "/stylesheets/style.css" # Static file - doesn't depend on API
}

# Set - CloudFront - Static content is cached on edge
cloudfront_configuration = {
  price_class  = "PriceClass_100"
  static_paths = ["/stylesheets/*", "/images/*"]
}
