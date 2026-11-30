# Tests - Edge module (mocked AWS, "terraform test" in modules/edge)

mock_provider "aws" {
  mock_data "aws_ec2_managed_prefix_list" {
    defaults = {
      id = "pl-cloudfront"
    }
  }
  mock_data "aws_cloudfront_cache_policy" {
    defaults = {
      id = "cache-policy-id"
    }
  }
  mock_data "aws_cloudfront_response_headers_policy" {
    defaults = {
      id = "response-headers-policy-id"
    }
  }
  mock_data "aws_cloudfront_origin_request_policy" {
    defaults = {
      id = "origin-request-policy-id"
    }
  }
  mock_resource "aws_lb" {
    defaults = {
      arn      = "arn:aws:elasticloadbalancing:us-east-2:123456789012:loadbalancer/app/test/1"
      dns_name = "alb.us-east-2.elb.amazonaws.com"
    }
  }
}

mock_provider "random" {}

variables {
  name                      = "devops-lab-prod"
  vpc_id                    = "vpc-123"
  public_subnet_ids         = ["subnet-1", "subnet-2"]
  backend_security_group_id = "sg-cluster"
  target = {
    port              = 4000
    health_check_path = "/stylesheets/style.css"
  }
  cloudfront_configuration = {
    static_paths = ["/stylesheets/*", "/images/*"]
  }
}

# Test - ALB is reachable only through CloudFront
run "cloudfront_only" {
  command = plan

  assert {
    condition     = aws_vpc_security_group_ingress_rule.alb_from_cloudfront.prefix_list_id == "pl-cloudfront" && aws_vpc_security_group_ingress_rule.alb_from_cloudfront.cidr_ipv4 == null
    error_message = "ALB must accept traffic only from CloudFront prefix list."
  }

  assert {
    condition     = aws_lb_listener.http.default_action[0].fixed_response[0].status_code == "403"
    error_message = "ALB must deny requests without secret header."
  }
}

# Test - HTTPS & caching
run "cloudfront" {
  command = plan

  assert {
    condition     = aws_cloudfront_distribution.main.default_cache_behavior[0].viewer_protocol_policy == "redirect-to-https"
    error_message = "HTTP must be redirected to HTTPS."
  }

  assert {
    condition     = length(aws_cloudfront_distribution.main.ordered_cache_behavior) == 2
    error_message = "Every static path must be cached."
  }
}

# Test - AWS name limits (ALB & target group - 32 chars)
run "names" {
  command = plan

  assert {
    condition     = length(aws_lb.main.name) <= 32 && length(aws_lb_target_group.app.name) <= 32
    error_message = "ALB & target group names must be 32 chars or less."
  }
}
