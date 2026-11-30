locals {
  # Header - Secret value sent by CloudFront, required by ALB (blocks direct access to ALB)
  origin_header = "X-Origin-Verify"
}

# =================== DATA SOURCES =================== #

# Prefix List - CloudFront origin-facing IPs (managed by AWS)
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

# Cache Policy - No caching (dynamic pages)
data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

# Cache Policy - Static content
data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

# Origin Request Policy - Forward headers, cookies & query (except Host - ALB has its own DNS name)
data "aws_cloudfront_response_headers_policy" "security_headers" {
  name = "Managed-SecurityHeadersPolicy"
}

data "aws_cloudfront_origin_request_policy" "all_viewer" {
  name = "Managed-AllViewerExceptHostHeader"
}

# ================= ORIGIN SECRET ==================== #

# Secret - Header value CloudFront -> ALB
resource "random_password" "origin_header" {
  length  = 32
  special = false
}

# ================= SECURITY GROUPS ================== #

# Security Group - ALB
resource "aws_security_group" "alb" {
  name        = "${var.name}-alb-sg"
  description = "ALB - HTTP from CloudFront only"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.name}-alb-sg"
  }
}

# Ingress - HTTP from CloudFront only
resource "aws_vpc_security_group_ingress_rule" "alb_from_cloudfront" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from CloudFront origin-facing servers"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# Egress - ALB to application pods
resource "aws_vpc_security_group_egress_rule" "alb_to_pods" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To application pods"
  referenced_security_group_id = var.backend_security_group_id
  from_port                    = var.target.port
  to_port                      = var.target.port
  ip_protocol                  = "tcp"
}

# Ingress - Pods from ALB (rule in EKS cluster security group)
resource "aws_vpc_security_group_ingress_rule" "pods_from_alb" {
  security_group_id            = var.backend_security_group_id
  description                  = "From ${var.name} ALB"
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = var.target.port
  to_port                      = var.target.port
  ip_protocol                  = "tcp"
}

# ======================= ALB ======================== #

# ALB - Public (reachable only from CloudFront)
resource "aws_lb" "main" {
  name               = "${var.name}-alb"
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids

  drop_invalid_header_fields = true

  tags = {
    Name = "${var.name}-alb"
  }
}

# Target Group - Pods IPs (registered by TargetGroupBinding in Kubernetes)
resource "aws_lb_target_group" "app" {
  name        = "${var.name}-tg"
  vpc_id      = var.vpc_id
  target_type = "ip"
  protocol    = "HTTP"
  port        = var.target.port

  # Faster pod rollouts - default is 300s
  deregistration_delay = 30

  health_check {
    path                = var.target.health_check_path
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "${var.name}-tg"
  }
}

# Listener - HTTP (TLS terminates on CloudFront), deny by default
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden"
      status_code  = "403"
    }
  }
}

# Listener Rule - Forward only requests with CloudFront secret header
resource "aws_lb_listener_rule" "from_cloudfront" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 1

  condition {
    http_header {
      http_header_name = local.origin_header
      values           = [random_password.origin_header.result]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# ==================== CLOUDFRONT ==================== #

# CloudFront - HTTPS with default *.cloudfront.net certificate (no own domain needed)
resource "aws_cloudfront_distribution" "main" {
  enabled         = true
  comment         = "${var.name} - HTTPS entrypoint"
  price_class     = var.cloudfront_configuration.price_class
  http_version    = "http2and3"
  is_ipv6_enabled = true

  origin {
    origin_id   = "alb"
    domain_name = aws_lb.main.dns_name

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only" # ALB has no certificate - no own domain
      origin_ssl_protocols   = ["TLSv1.2"]
    }

    custom_header {
      name  = local.origin_header
      value = random_password.origin_header.result
    }
  }

  # Default - Dynamic pages, no cache
  default_cache_behavior {
    target_origin_id           = "alb"
    viewer_protocol_policy     = "redirect-to-https"
    allowed_methods            = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods             = ["GET", "HEAD"]
    compress                   = true
    cache_policy_id            = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id   = data.aws_cloudfront_origin_request_policy.all_viewer.id
    response_headers_policy_id = data.aws_cloudfront_response_headers_policy.security_headers.id
  }

  # Static content - Cached on CloudFront edge
  dynamic "ordered_cache_behavior" {
    for_each = var.cloudfront_configuration.static_paths

    content {
      path_pattern               = ordered_cache_behavior.value
      target_origin_id           = "alb"
      viewer_protocol_policy     = "redirect-to-https"
      allowed_methods            = ["GET", "HEAD"]
      cached_methods             = ["GET", "HEAD"]
      compress                   = true
      cache_policy_id            = data.aws_cloudfront_cache_policy.optimized.id
      response_headers_policy_id = data.aws_cloudfront_response_headers_policy.security_headers.id
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = {
    Name = "${var.name}-cdn"
  }
}
