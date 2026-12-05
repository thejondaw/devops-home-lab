region = "us-east-2"

environment = "prod"

target = {
  port              = 4000
  health_check_path = "/stylesheets/style.css" # Static file - doesn't depend on API
}

# Cached on edge
cloudfront_configuration = {
  price_class  = "PriceClass_100"
  static_paths = ["/stylesheets/*", "/images/*"]
}
