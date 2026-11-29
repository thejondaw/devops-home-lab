# Tests - Platform module (mocked AWS, Helm & kubectl, "terraform test" in modules/platform)

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "us-east-2"
      name   = "us-east-2"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

mock_provider "helm" {}

mock_provider "kubectl" {}

variables {
  name                 = "devops-pet-project-prod"
  region               = "us-east-2"
  cluster_name         = "devops-pet-project-prod"
  vpc_id               = "vpc-123"
  secrets_manager_arns = ["arn:aws:secretsmanager:us-east-2:123456789012:secret:rds!db-1"]
  gitops = {
    repo_url = "https://github.com/thejondaw/devops-pet-project.git"
  }
  apps_values = {
    environment = "prod"
    database = {
      host      = "db.local"
      port      = 5432
      name      = "devopsdb"
      secretArn = "arn:aws:secretsmanager:us-east-2:123456789012:secret:rds!db-1"
    }
  }
}

# Test - Root ArgoCD Application gets Terraform values & defaults
run "argocd_root_app" {
  command = plan

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.database.host == "db.local"
    error_message = "Terraform values must be passed to root Application."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.targetRevision == "master"
    error_message = "targetRevision default must be applied."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.path == "k8s/argocd/apps"
    error_message = "Root Application must point to app-of-apps chart."
  }
}
