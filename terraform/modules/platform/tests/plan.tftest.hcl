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
  name         = "devops-home-lab-prod"
  region       = "us-east-2"
  cluster_name = "devops-home-lab-prod"
  vpc_id       = "vpc-123"
  karpenter = {
    subnet_ids        = ["subnet-a", "subnet-b"]
    security_group_id = "sg-cluster"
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
}

run "karpenter_nodes_cheap_and_locked_down" {
  command = plan

  assert {
    condition = contains(
      [for r in yamldecode(kubectl_manifest.karpenter_node_pool.yaml_body).spec.template.spec.requirements : r.values if r.key == "karpenter.sh/capacity-type"],
      ["spot"]
    )
    error_message = "Karpenter must buy ONLY spot capacity."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.karpenter_node_pool.yaml_body).spec.limits.cpu == 8
    error_message = "NodePool must have CPU limit - cost cap for HPA bursts."
  }

  assert {
    condition     = yamldecode(kubectl_manifest.karpenter_node_class.yaml_body).spec.metadataOptions.httpTokens == "required"
    error_message = "Karpenter nodes must enforce IMDSv2."
  }

  assert {
    condition     = alltrue([for d in yamldecode(kubectl_manifest.karpenter_node_class.yaml_body).spec.blockDeviceMappings : d.ebs.encrypted])
    error_message = "Karpenter node disks must be encrypted."
  }

  # Bottlerocket WITHOUT xvdb = node never joins
  assert {
    condition     = [for d in yamldecode(kubectl_manifest.karpenter_node_class.yaml_body).spec.blockDeviceMappings : d.deviceName] == ["/dev/xvda", "/dev/xvdb"]
    error_message = "Bottlerocket needs OS (xvda) & data (xvdb) volumes."
  }

  assert {
    condition     = !endswith(yamldecode(kubectl_manifest.karpenter_node_class.yaml_body).spec.amiSelectorTerms[0].alias, "@latest")
    error_message = "AMI must be pinned - @latest replaces nodes on every AMI release."
  }

  assert {
    condition     = [for t in yamldecode(kubectl_manifest.karpenter_node_class.yaml_body).spec.subnetSelectorTerms : t.id] == ["subnet-a", "subnet-b"]
    error_message = "Karpenter nodes must use given private subnets."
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
    condition     = yamldecode(kubectl_manifest.karpenter_node_pool.yaml_body).spec.limits.cpu == 4
    error_message = "cpu_limit override must reach NodePool."
  }

  assert {
    condition     = startswith(yamldecode(kubectl_manifest.karpenter_node_class.yaml_body).spec.amiSelectorTerms[0].alias, "bottlerocket@v")
    error_message = "Null ami_alias must fall back to pinned default."
  }
}

