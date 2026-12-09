# 0009. Autoscaling: Karpenter & HPA

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

- Fixed `replicaCount: 2` and one managed node group (2 x t3.medium SPOT, min 2 / max 3) - NOTHING scaled: no HPA, no node autoscaler
- `max_size` was decorative - no Cluster Autoscaler to use it
- SPOT reclaim (2 min notice) was handled ONLY by PDB + 2 replicas, NOT by draining in advance

## Decision

| What | How |
| --- | --- |
| Pods | HPA `autoscaling/v2`, 2-6 replicas, CPU 70% of requests. Deployment drops `replicas` - ArgoCD self-heal does NOT fight HPA |
| Nodes | Karpenter 1.15.4 (supports EKS 1.36), NodePool `apps`: spot ONLY, t/c/m, gen > 2, 2-4 vCPU, > 4 GiB |
| Placement | App pods `nodeSelector: karpenter.sh/nodepool=apps` (root app values). Managed group stays for system pods & Karpenter controller |
| Cost cap | NodePool `limits.cpu: 8` - HPA burst can NOT buy more |
| Spot | SQS interruption queue + EventBridge (spot, rebalance, health, state change) - drain BEFORE reclaim |
| Hardening | IMDSv2 ONLY, hop limit 1 (pods use Pod Identity), encrypted gp3, private subnets, cluster SG by ID - NO discovery tags |
| AMI | Pinned - new AMI = reviewed change, NOT surprise replacement. Bump by hand from SSM. Bottlerocket since [ADR-0011](0011-cluster-hardening.md) |
| IAM, queue | `terraform-aws-modules/eks//modules/karpenter` ~> 21.30 (official example), Pod Identity |
| Destroy | Terraform: root app -> NodePool -> EC2NodeClass (finalizers wait) -> chart. `ansible/pre-destroy.yml` before destroy: delete NodePools, fallback terminate instances tagged for THIS cluster |
| Max pods | Karpenter default (ENI limit, 17 on t3.medium) - NOT 110 like managed group: kube-reserved grows with maxPods |

Prices: us-east-2, AWS Pricing API & spot price history 2026-12-09.

| Component | Price | Per hour |
| --- | --- | --- |
| App nodes, 1-2 x t3a.medium spot | $0.009-0.012/h each (t3.medium $0.012-0.014, on-demand $0.0416) | $0.01-0.025 |
| gp3 20 GiB per node | $0.16/GB-month (API) | ~$0.004 per node |
| SQS | $0.40/million, ~130k long-poll requests/month - free tier 1M | $0 |
| EventBridge | AWS service events to default bus | $0 |
| Controller | 2 pods on existing managed nodes | $0 |
| **Total delta** | Normal / burst at 8 vCPU cap | **+$0.02 / +$0.07** |

## Consequences

- Environment ~$0.22/h instead of ~$0.20/h, worst case ~$0.27/h - capped by NodePool limit
- Apply ~2-3 min longer: Karpenter must launch app nodes before ArgoCD apps get Healthy
- Smoke test checks HPA exists & app pods run ONLY on Karpenter nodes
- Instances, launch templates & instance profile live outside Terraform state - destroy order & pre-destroy playbook matter. Uninstalling Karpenter by hand BEFORE deleting NodePools leaves orphans
- Managed group (2 x t3.medium) is NOT autoscaled - system load is flat. Supersedes node part of [ADR-0005](0005-cost-optimized-single-environment.md)
