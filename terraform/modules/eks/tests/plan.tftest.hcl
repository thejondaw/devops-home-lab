# Tests - EKS module (mocked AWS, "terraform test" in modules/eks)

mock_provider "aws" {}

variables {
  cluster_name         = "devops-pet-project-test"
  cluster_subnet_ids   = ["subnet-1", "subnet-2"]
  node_subnet_ids      = ["subnet-1", "subnet-2"]
  admin_principal_arns = ["arn:aws:iam::123456789012:role/github-actions-role"]
  eks_configuration = {
    version        = "1.36"
    min_size       = 2
    max_size       = 3
    instance_types = ["t3.medium", "t3a.medium"]
    disk_size      = 20
  }
}

# Test - Access only through explicit access entries
run "access" {
  command = plan

  assert {
    condition     = aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions == false
    error_message = "Cluster creator must not get hidden admin access."
  }

  assert {
    condition     = length(aws_eks_access_policy_association.admins) == 1
    error_message = "Every admin principal must get cluster-admin policy."
  }
}

# Test - Nodes are SPOT
run "nodes" {
  command = plan

  assert {
    condition     = aws_eks_node_group.this.capacity_type == "SPOT"
    error_message = "Node group must use SPOT capacity."
  }
}

# Test - Unsupported Kubernetes version is rejected
run "bad_version" {
  command = plan

  variables {
    eks_configuration = {
      version        = "1.28"
      min_size       = 1
      max_size       = 1
      instance_types = ["t3.medium"]
      disk_size      = 20
    }
  }

  expect_failures = [var.eks_configuration]
}
