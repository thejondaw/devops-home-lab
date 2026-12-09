# ============== ArgoCD =============== #

# NO public LoadBalancer - port-forward ONLY
resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.chart_versions.argocd

  atomic           = true # Failed install rolled back - apply can be re-run
  namespace        = "argocd"
  create_namespace = true

  values = [<<-EOF
    server:
      service:
        type: ClusterIP

    dex:
      enabled: false

    controller:
      replicas: 1
      # Caches EVERY cluster resource - 256Mi OOMKilled on sync once Kyverno, Karpenter, Falco CRDs landed (~73)
      resources:
        limits:
          cpu: 200m
          memory: 768Mi
        requests:
          cpu: 100m
          memory: 256Mi

    redis:
      resources:
        limits:
          cpu: 100m
          memory: 128Mi
        requests:
          cpu: 50m
          memory: 64Mi
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [helm_release.aws_lb_controller]
}

# ===== AWS Load Balancer Controller ===== #

module "aws_lb_controller_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  name                            = "${var.name}-aws-lb-controller"
  use_name_prefix                 = false # Full name - prefix is limited to 38 chars
  attach_aws_lb_controller_policy = true

  associations = {
    controller = {
      cluster_name    = var.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

resource "helm_release" "aws_lb_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_versions.aws_load_balancer_controller

  atomic    = true # Failed install rolled back - apply can be re-run
  namespace = "kube-system"

  values = [<<-EOF
    clusterName: ${var.cluster_name}
    region: ${var.region}
    vpcId: ${var.vpc_id}
    serviceAccount:
      create: true
      name: aws-load-balancer-controller
  EOF
  ]

  depends_on = [module.aws_lb_controller_pod_identity]
}

# ========= External Secrets ========== #

module "external_secrets_pod_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  name                                  = "${var.name}-external-secrets"
  use_name_prefix                       = false # Full name - prefix is limited to 38 chars
  attach_external_secrets_policy        = true
  external_secrets_secrets_manager_arns = var.secrets_manager_arns

  associations = {
    operator = {
      cluster_name    = var.cluster_name
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
  }
}

# Secrets Manager -> Kubernetes Secrets
resource "helm_release" "external_secrets" {
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  version    = var.chart_versions.external_secrets

  atomic           = true # Failed install rolled back - apply can be re-run
  namespace        = "external-secrets"
  create_namespace = true

  values = [<<-EOF
    installCRDs: true
    serviceAccount:
      create: true
      name: external-secrets
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [module.external_secrets_pod_identity, helm_release.aws_lb_controller]
}

resource "kubectl_manifest" "cluster_secret_store" {
  yaml_body = <<-EOF
    apiVersion: external-secrets.io/v1
    kind: ClusterSecretStore
    metadata:
      name: aws-secrets-manager
    spec:
      provider:
        aws:
          service: SecretsManager
          region: ${var.region}
  EOF

  depends_on = [helm_release.external_secrets]
}

# ============== Reloader ============== #

# Restarts pods on Secret change (RDS password rotation)
resource "helm_release" "reloader" {
  name       = "reloader"
  repository = "https://stakater.github.io/stakater-charts"
  chart      = "reloader"
  version    = var.chart_versions.reloader

  atomic    = true # Failed install rolled back - apply can be re-run
  namespace = "kube-system"

  values = [<<-EOF
    reloader:
      deployment:
        resources:
          limits:
            cpu: 50m
            memory: 64Mi
          requests:
            cpu: 10m
            memory: 32Mi
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [helm_release.aws_lb_controller]
}

# ============== Karpenter ============== #

# Controller role (Pod Identity), node role + access entry, SQS interruption queue + EventBridge rules
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 21.30"

  cluster_name = var.cluster_name

  iam_role_name                 = "${var.name}-karpenter"
  iam_role_use_name_prefix      = false
  node_iam_role_name            = "${var.name}-karpenter-node" # EC2NodeClass spec.role
  node_iam_role_use_name_prefix = false
  # Fluent Bit & CloudWatch agent use NODE role - without it app & Falco logs from these nodes NEVER reach CloudWatch
  node_iam_role_additional_policies = {
    CloudWatchAgentServerPolicy = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  }
  queue_name = "${var.name}-karpenter"

  # Controller policy > 6144 chars (managed policy limit) - inline allows 10240. Module docs suggest this for LimitExceeded
  enable_inline_policy = true

  create_pod_identity_association = true
  namespace                       = "kube-system"
  service_account                 = "karpenter"
}

# Chart from public ECR - anonymous pull, NO token
resource "helm_release" "karpenter" {
  name       = "karpenter"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = var.chart_versions.karpenter

  atomic    = true # Failed install rolled back - apply can be re-run
  namespace = "kube-system"

  # Runs ONLY on managed nodes (chart affinity: NOT on nodes it creates)
  values = [<<-EOF
    serviceAccount:
      name: karpenter
    settings:
      clusterName: ${var.cluster_name}
      interruptionQueue: ${module.karpenter.queue_name}
    controller:
      resources:
        requests:
          cpu: 100m
          memory: 256Mi
        limits:
          memory: 512Mi
  EOF
  ]

  # LB controller webhook mutates EVERY Service - MUST be ready first
  depends_on = [module.karpenter, helm_release.aws_lb_controller]
}

# Destroy: finalizer waits until Karpenter terminated ALL its instances - controller still running
resource "kubectl_manifest" "karpenter_node_class" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.k8s.aws/v1"
    kind       = "EC2NodeClass"
    metadata = {
      name = "apps"
    }
    spec = {
      role = module.karpenter.node_iam_role_name
      # Pinned - new AMI = reviewed change, NOT surprise node replacement
      amiSelectorTerms           = [{ alias = var.karpenter.ami_alias }]
      subnetSelectorTerms        = [for id in var.karpenter.subnet_ids : { id = id }]
      securityGroupSelectorTerms = [{ id = var.karpenter.security_group_id }]
      metadataOptions = {
        httpTokens              = "required" # IMDSv2 ONLY
        httpPutResponseHopLimit = 1          # Pods NOT reach IMDS - Pod Identity instead
      }
      # Bottlerocket: xvda = read-only OS, xvdb = containers & logs. Set here = NO Karpenter defaults
      blockDeviceMappings = [for device, size in { "/dev/xvda" = "4Gi", "/dev/xvdb" = "20Gi" } : {
        deviceName = device
        ebs = {
          volumeSize = size
          volumeType = "gp3"
          encrypted  = true
        }
      }]
      # Provider default_tags do NOT reach Karpenter instances - leftover checks need them
      tags = {
        Project   = "devops-home-lab"
        Name      = "${var.cluster_name}-apps"
        ManagedBy = "karpenter"
      }
    }
  })

  wait       = true
  depends_on = [helm_release.karpenter]
}

resource "kubectl_manifest" "karpenter_node_pool" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata = {
      name = "apps"
    }
    spec = {
      template = {
        spec = {
          nodeClassRef = {
            group = "karpenter.k8s.aws"
            kind  = "EC2NodeClass"
            name  = "apps"
          }
          requirements = [
            { key = "karpenter.sh/capacity-type", operator = "In", values = ["spot"] },
            { key = "kubernetes.io/arch", operator = "In", values = ["amd64"] },
            { key = "karpenter.k8s.aws/instance-category", operator = "In", values = ["t", "c", "m"] },
            { key = "karpenter.k8s.aws/instance-generation", operator = "Gt", values = ["2"] },
            # 2-4 vCPU, 4+ GiB - small & cheap, ENI pod limit still fits apps
            { key = "karpenter.k8s.aws/instance-cpu", operator = "In", values = ["2", "4"] },
            { key = "karpenter.k8s.aws/instance-memory", operator = "Gt", values = ["3999"] },
          ]
          expireAfter = "168h" # Weekly fresh nodes - patched AMI on next alias bump
        }
      }
      # Cost cap: HPA burst can NOT buy more than this
      limits = {
        cpu = var.karpenter.cpu_limit
      }
      disruption = {
        consolidationPolicy = "WhenEmptyOrUnderutilized"
        consolidateAfter    = "1m"
      }
    }
  })

  wait       = true
  depends_on = [kubectl_manifest.karpenter_node_class]
}

# ========== ArgoCD - App of Apps ========== #

# Root app - LAST created, FIRST deleted: finalizer removes apps while controllers still run
# Admission control - ONLY policies from this module (ADR-0012). Background, cleanup & reports controllers off - NOT used
resource "helm_release" "kyverno" {
  name       = "kyverno"
  repository = "https://kyverno.github.io/kyverno"
  chart      = "kyverno"
  version    = var.chart_versions.kyverno

  atomic           = true
  namespace        = "kyverno"
  create_namespace = true

  values = [<<-EOF
    backgroundController:
      enabled: false
    cleanupController:
      enabled: false
    reportsController:
      enabled: false
    webhooksCleanup:
      enabled: true # Uninstall removes webhooks - destroy NOT blocked by dead webhook
  EOF
  ]

  depends_on = [helm_release.aws_lb_controller]
}

# Runtime detection on EVERY node (ADR-0013). JSON to stdout -> Container Insights -> metric filter & alarm (monitoring)
# modern eBPF - NO kernel module, works on AL2023 & Bottlerocket
resource "helm_release" "falco" {
  name       = "falco"
  repository = "https://falcosecurity.github.io/charts"
  chart      = "falco"
  version    = var.chart_versions.falco

  atomic           = true
  namespace        = "falco"
  create_namespace = true

  values = [<<-EOF
    driver:
      kind: modern_ebpf
    falco:
      json_output: true
      json_include_output_property: true
      priority: notice # Default debug - noise & log cost
    # Controllers talk to API BY DESIGN - otherwise alarm fires nonstop. app namespace stays watched
    customRules:
      system-namespaces.yaml: |-
        - macro: user_known_contact_k8s_api_server_activities
          condition: k8s.ns.name in (kube-system, argocd, kyverno, external-secrets, amazon-cloudwatch, falco)
          override:
            condition: replace
    falcoctl:
      artifact:
        follow:
          enabled: false # Rules fixed at install - NO silent changes mid-run
    resources:
      requests:
        cpu: 50m
        memory: 256Mi
      limits:
        cpu: 500m
        memory: 512Mi
  EOF
  ]

  depends_on = [helm_release.aws_lb_controller]
}

locals {
  image_prefix = trimsuffix(var.image_signing.images, "*") # ghcr.io/<owner>/<repo>/
}

# Native admission (NO Kyverno): app pods ONLY from our repository - incl. init & debug containers
# Kyverno ImageValidatingPolicy sees ONLY images matching its glob - foreign images would pass there
resource "kubectl_manifest" "image_registry_policy" {
  yaml_body = yamlencode({
    apiVersion = "admissionregistration.k8s.io/v1"
    kind       = "ValidatingAdmissionPolicy"
    metadata = {
      name = "app-images-own-registry"
    }
    spec = {
      failurePolicy = "Fail"
      matchConstraints = {
        resourceRules = [{
          apiGroups   = [""]
          apiVersions = ["v1"]
          operations  = ["CREATE", "UPDATE"]
          resources   = ["pods", "pods/ephemeralcontainers"]
        }]
      }
      variables = [{
        name       = "images"
        expression = <<-EOT
          object.spec.containers.map(c, c.image)
          + (has(object.spec.initContainers) ? object.spec.initContainers.map(c, c.image) : [])
          + (has(object.spec.ephemeralContainers) ? object.spec.ephemeralContainers.map(c, c.image) : [])
        EOT
      }]
      validations = [{
        expression        = "variables.images.all(i, i.startsWith('${local.image_prefix}'))"
        messageExpression = "'Images ONLY from ${local.image_prefix}, got: ' + variables.images.filter(i, !i.startsWith('${local.image_prefix}')).join(', ')"
      }]
    }
  })
}

resource "kubectl_manifest" "image_registry_policy_binding" {
  yaml_body = yamlencode({
    apiVersion = "admissionregistration.k8s.io/v1"
    kind       = "ValidatingAdmissionPolicyBinding"
    metadata = {
      name = "app-images-own-registry"
    }
    spec = {
      policyName        = yamldecode(kubectl_manifest.image_registry_policy.yaml_body).metadata.name
      validationActions = ["Deny"]
      matchResources = {
        namespaceSelector = {
          matchLabels = { "kubernetes.io/metadata.name" = var.image_signing.namespace }
        }
      }
    }
  })
}

# Pods in app namespace: cosign keyless signature from OUR CI. Unsigned / wrong signer = rejected
resource "kubectl_manifest" "image_policy" {
  yaml_body = yamlencode({
    apiVersion = "policies.kyverno.io/v1"
    kind       = "ImageValidatingPolicy"
    metadata = {
      name = "signed-app-images"
    }
    spec = {
      validationActions = ["Deny"]
      failurePolicy     = "Fail" # Kyverno down = NO new app pods, NOT unverified ones
      webhookConfiguration = {
        timeoutSeconds = 15 # Registry & Rekor lookups
      }
      evaluation = {
        background = { enabled = false }
      }
      matchConstraints = {
        namespaceSelector = {
          matchLabels = { "kubernetes.io/metadata.name" = var.image_signing.namespace }
        }
        resourceRules = [{
          apiGroups   = [""]
          apiVersions = ["v1"]
          operations  = ["CREATE", "UPDATE"]
          resources   = ["pods"]
        }]
      }
      matchImageReferences = [{ glob = var.image_signing.images }]
      # Tags stay as in Git - digest rewrite would fight ArgoCD
      validationConfigurations = {
        mutateDigest = false
        verifyDigest = false
        required     = true
      }
      # Official sample: https://kyverno.io/docs/policy-types/image-validating-policy/
      attestors = [{
        name = "ci"
        cosign = {
          keyless = {
            identities = [{
              issuer        = "https://token.actions.githubusercontent.com"
              subjectRegExp = var.image_signing.signer_subject
            }]
          }
          ctlog = { url = "https://rekor.sigstore.dev" }
        }
      }]
      validations = [{
        expression = "images.containers.map(image, verifyImageSignatures(image, [attestors.ci])).all(e, e > 0)"
        message    = "Image NOT signed by CI (cosign keyless)"
      }]
    }
  })

  depends_on = [helm_release.kyverno]
}

resource "kubectl_manifest" "argocd_root_app" {
  yaml_body = yamlencode({
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name       = "apps"
      namespace  = "argocd"
      finalizers = ["resources-finalizer.argocd.argoproj.io"]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.gitops.repo_url
        targetRevision = var.gitops.target_revision
        path           = var.gitops.path
        helm = {
          valuesObject = merge(var.apps_values, {
            repoURL        = var.gitops.repo_url
            targetRevision = var.gitops.target_revision
            nodeSelector   = { "karpenter.sh/nodepool" = yamldecode(kubectl_manifest.karpenter_node_pool.yaml_body).metadata.name }
          })
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "argocd"
      }
      syncPolicy = {
        automated = {
          prune    = true
          selfHeal = true
        }
      }
    }
  })

  # Destroy waits for finalizer
  wait = true

  # Apps run ONLY on Karpenter nodes - NodePool first, image policy first. Destroy: apps gone BEFORE nodes
  depends_on = [
    helm_release.argocd,
    helm_release.aws_lb_controller,
    helm_release.reloader,
    kubectl_manifest.image_policy,
    kubectl_manifest.image_registry_policy_binding,
    kubectl_manifest.cluster_secret_store,
    kubectl_manifest.karpenter_node_pool
  ]
}
