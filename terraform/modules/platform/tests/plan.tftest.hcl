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
  argocd_values = "server:\n  service:\n    type: ClusterIP\n"
  name          = "devops-home-lab-prod"
  region        = "us-east-2"
  cluster_name  = "devops-home-lab-prod"
  vpc_id        = "vpc-123"
  karpenter = {
    subnet_ids        = ["subnet-a", "subnet-b"]
    security_group_id = "sg-cluster"
  }
  image_signing = {
    namespace      = "app"
    images         = "ghcr.io/example/devops-home-lab/*"
    signer_subject = "^https://github\\.com/example/devops-home-lab/\\.github/workflows/_app\\.yaml@refs/heads/(release|hotfix)/.+$"
  }
  secrets_manager_arns = ["arn:aws:secretsmanager:us-east-2:123456789012:secret:rds!db-1"]
  gitops = {
    repo_url = "https://github.com/thejondaw/devops-home-lab.git"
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

run "argocd_root_app" {
  command = plan

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.database.host == "db.local"
    error_message = "Terraform values must be passed to root Application."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.targetRevision == "main"
    error_message = "targetRevision default must be applied."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.path == "k8s/argocd/apps"
    error_message = "Root Application must point to app-of-apps chart."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.nodeSelector["karpenter.sh/nodepool"] == "apps"
    error_message = "Apps must be pinned to Karpenter NodePool."
  }

  # Same file as local k3d - NO second copy of ArgoCD settings
  assert {
    condition     = length(helm_release.argocd.values) == 1 && helm_release.argocd.values[0] == var.argocd_values
    error_message = "ArgoCD must use shared values file ONLY."
  }
}

run "addons_get_environment_data" {
  command = plan

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["aws-load-balancer-controller"].values.vpcId == "vpc-123"
    error_message = "LB controller must get VPC."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter"].values.settings.interruptionQueue == "devops-home-lab-prod-karpenter"
    error_message = "Karpenter must get interruption queue."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter-nodes"].values.subnetIds == ["subnet-a", "subnet-b"]
    error_message = "Karpenter nodes must use given private subnets."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter-nodes"].values.nodeRole == "devops-home-lab-prod-karpenter-node"
    error_message = "NodeClass must use Karpenter node role."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter-nodes"].values.cpuLimit == 8
    error_message = "NodePool must have CPU limit - cost cap for HPA bursts."
  }

  assert {
    condition     = !endswith(yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter-nodes"].values.amiAlias, "@latest")
    error_message = "AMI must be pinned - @latest replaces nodes on every AMI release."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["grafana"].values.env.AWS_REGION == "us-east-2"
    error_message = "Grafana must get region for CloudWatch."
  }
}

run "karpenter_cpu_limit_override" {
  command = plan

  variables {
    karpenter = {
      subnet_ids        = ["subnet-a"]
      security_group_id = "sg-cluster"
      cpu_limit         = 4
      ami_alias         = null # null = module default
    }
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter-nodes"].values.cpuLimit == 4
    error_message = "cpu_limit override must reach NodePool."
  }

  assert {
    condition     = startswith(yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["karpenter-nodes"].values.amiAlias, "bottlerocket@v")
    error_message = "Null ami_alias must fall back to pinned default."
  }
}

run "app_images_signed_and_ours_only" {
  command = plan

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["admission-policies"].values.images == "ghcr.io/example/devops-home-lab/*"
    error_message = "Admission policies must get our repository prefix."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["admission-policies"].values.namespace == "app"
    error_message = "Admission policies must cover app namespace."
  }

  assert {
    condition     = startswith(yamldecode(kubectl_manifest.argocd_root_app.yaml_body).spec.source.helm.valuesObject.addons["admission-policies"].values.signerSubject, "^https://github\\.com/")
    error_message = "Signer must be anchored GitHub workflow identity."
  }
}

run "image_signing_rejects_wildcard_registry" {
  command = plan

  variables {
    image_signing = {
      namespace      = "app"
      images         = "ghcr.io/*"
      signer_subject = ".*"
    }
  }

  expect_failures = [var.image_signing]
}
