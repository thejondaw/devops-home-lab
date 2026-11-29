# ================== IAM RESOURCES ================== #

# IAM Role - EKS Cluster
resource "aws_iam_role" "cluster" {
  name = "${var.cluster_name}-cluster-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "eks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# Attach - Required Policy - Cluster
resource "aws_iam_role_policy_attachment" "cluster" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
  role       = aws_iam_role.cluster.name
}

# IAM Role - Node Group
resource "aws_iam_role" "node_group" {
  name = "${var.cluster_name}-node-group-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# Attach - Required Policies - Node Group
resource "aws_iam_role_policy_attachment" "node_group" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
    "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  ])

  policy_arn = each.value
  role       = aws_iam_role.node_group.name
}

# ================ CLOUDWATCH LOGS ================== #

# CloudWatch - Log Group - Control Plane
resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = var.log_retention_days
}

# CloudWatch - Log Groups - Container Insights (created by Terraform to set retention, default is "never expire")
resource "aws_cloudwatch_log_group" "container_insights" {
  for_each = toset(["application", "dataplane", "host", "performance"])

  name              = "/aws/containerinsights/${var.cluster_name}/${each.value}"
  retention_in_days = var.log_retention_days
}

# ================== EKS CLUSTER =================== #

# EKS Cluster
resource "aws_eks_cluster" "this" {
  name     = var.cluster_name
  role_arn = aws_iam_role.cluster.arn
  version  = var.eks_configuration.version

  vpc_config {
    subnet_ids              = var.cluster_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = true
  }

  # Access - Only explicit admins (access entries below), creator gets no hidden access
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }

  # Control Plane Logs - Audit & Auth only ("api", "controllerManager", "scheduler" - noisy & costly)
  enabled_cluster_log_types = ["audit", "authenticator"]

  depends_on = [
    aws_cloudwatch_log_group.cluster,
    aws_iam_role_policy_attachment.cluster
  ]
}

# ================== ACCESS ENTRIES ================= #

# Access Entry - Cluster Admins
resource "aws_eks_access_entry" "admins" {
  for_each = toset(var.admin_principal_arns)

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value
}

# Access Policy - Cluster Admin
resource "aws_eks_access_policy_association" "admins" {
  for_each = toset(var.admin_principal_arns)

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_eks_access_entry.admins[each.value].principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

# =================== NODE GROUP =================== #

# EKS - Node Group
resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.cluster_name}-nodes"
  node_role_arn   = aws_iam_role.node_group.arn
  subnet_ids      = var.node_subnet_ids

  capacity_type  = var.eks_configuration.capacity_type
  ami_type       = "AL2023_x86_64_STANDARD"
  instance_types = var.eks_configuration.instance_types
  disk_size      = var.eks_configuration.disk_size

  scaling_config {
    desired_size = var.eks_configuration.min_size
    min_size     = var.eks_configuration.min_size
    max_size     = var.eks_configuration.max_size
  }

  update_config {
    max_unavailable = 1
  }

  # Networking add-ons first - node group reads max pods from VPC CNI (prefix delegation)
  depends_on = [
    aws_iam_role_policy_attachment.node_group,
    aws_eks_addon.networking
  ]

  # Desired size can be changed manually (scale to 0 when not used)
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

# ================== POD IDENTITY =================== #

# IAM Role - EBS CSI Driver (EKS Pod Identity)
resource "aws_iam_role" "ebs_csi" {
  name = "${var.cluster_name}-ebs-csi-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "pods.eks.amazonaws.com"
        }
        Action = ["sts:AssumeRole", "sts:TagSession"]
      }
    ]
  })
}

# Attach - AWS Managed Policy - EBS CSI Driver
resource "aws_iam_role_policy_attachment" "ebs_csi" {
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
  role       = aws_iam_role.ebs_csi.name
}

# ================== EKS ADD-ONS ==================== #

# Add-ons - Networking (before nodes, latest version for cluster is picked by AWS)
resource "aws_eks_addon" "networking" {
  for_each = {
    # VPC CNI - Prefix delegation: ~110 pods per node instead of 17 on t3.medium
    #         - Network Policy: enforce Kubernetes NetworkPolicy resources
    "vpc-cni" = jsonencode({
      enableNetworkPolicy = "true"
      env = {
        ENABLE_PREFIX_DELEGATION = "true"
        WARM_PREFIX_TARGET       = "1"
      }
    })
    "kube-proxy"             = null
    "eks-pod-identity-agent" = null
  }

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  configuration_values        = each.value
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

# Add-ons - Core (after nodes - need running pods)
resource "aws_eks_addon" "core" {
  for_each = toset([
    "coredns",
    "metrics-server"
  ])

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.value
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.this]
}

# Add-on - EBS CSI Driver
resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  pod_identity_association {
    role_arn        = aws_iam_role.ebs_csi.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [aws_eks_addon.core]
}

# Add-on - CloudWatch Observability (Container Insights + Fluent Bit -> CloudWatch Logs)
# Basic metrics only - "enhanced" Container Insights & Application Signals are billed per metric
resource "aws_eks_addon" "cloudwatch" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "amazon-cloudwatch-observability"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  configuration_values = jsonencode({
    agent = {
      config = {
        logs = {
          metrics_collected = {
            kubernetes = {
              enhanced_container_insights = false
            }
          }
        }
      }
    }
    containerLogs = {
      enabled = true
    }
  })

  depends_on = [
    aws_eks_addon.core,
    aws_cloudwatch_log_group.container_insights
  ]
}
