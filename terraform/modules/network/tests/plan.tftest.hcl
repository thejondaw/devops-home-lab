# Tests - Network module (mocked AWS, "terraform test" in modules/network)

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "us-east-2"
      name   = "us-east-2"
    }
  }
  mock_data "aws_ami" {
    defaults = {
      id           = "ami-12345678"
      architecture = "arm64"
    }
  }
  mock_data "aws_vpc" {
    defaults = {
      cidr_block = "10.0.0.0/16"
    }
  }
  mock_resource "aws_vpc" {
    defaults = {
      id         = "vpc-123"
      cidr_block = "10.0.0.0/16"
    }
  }
}

variables {
  name = "devops-pet-project-test"
  vpc_configuration = {
    cidr = "10.0.0.0/16"
    azs  = ["us-east-2a", "us-east-2b"]
    subnets = {
      public   = ["10.0.1.0/24", "10.0.2.0/24"]
      app      = ["10.0.16.0/20", "10.0.32.0/20"]
      database = ["10.0.101.0/24", "10.0.102.0/24"]
    }
  }
}

# Test - Subnets of every tier in every AZ
run "two_azs" {
  command = plan

  assert {
    condition     = length(aws_subnet.public) == 2 && length(aws_subnet.app) == 2 && length(aws_subnet.database) == 2
    error_message = "Each tier must have one subnet per AZ."
  }

  assert {
    condition     = aws_subnet.app["us-east-2b"].cidr_block == "10.0.32.0/20"
    error_message = "Subnet CIDRs must follow AZ order."
  }

  assert {
    condition     = length(aws_route_table_association.public) == 2 && length(aws_route_table_association.app) == 2 && length(aws_route_table_association.database) == 2
    error_message = "All subnets must be associated with route tables."
  }

  assert {
    condition     = aws_subnet.public["us-east-2a"].tags["kubernetes.io/role/elb"] == "1"
    error_message = "Public subnets must be tagged for load balancers."
  }
}

# Test - Tier with wrong number of CIDRs is rejected
run "bad_tier_length" {
  command = plan

  variables {
    vpc_configuration = {
      cidr = "10.0.0.0/16"
      azs  = ["us-east-2a", "us-east-2b"]
      subnets = {
        public   = ["10.0.1.0/24"]
        app      = ["10.0.16.0/20", "10.0.32.0/20"]
        database = ["10.0.101.0/24", "10.0.102.0/24"]
      }
    }
  }

  expect_failures = [var.vpc_configuration]
}

# Test - Single AZ is rejected (EKS, ALB & RDS need 2+)
run "one_az" {
  command = plan

  variables {
    vpc_configuration = {
      cidr = "10.0.0.0/16"
      azs  = ["us-east-2a"]
      subnets = {
        public   = ["10.0.1.0/24"]
        app      = ["10.0.16.0/20"]
        database = ["10.0.101.0/24"]
      }
    }
  }

  expect_failures = [var.vpc_configuration]
}
