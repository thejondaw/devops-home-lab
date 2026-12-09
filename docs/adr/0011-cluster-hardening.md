# 0011. Cluster hardening: NetworkPolicy & Bottlerocket

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

- NetworkPolicy covered ONLY ingress to api. Egress open: compromised pod (apps vulnerable on purpose, ADR-0002) could reach internet via NAT, other namespaces, kube API
- Karpenter app nodes ran AL2023: general-purpose OS, package manager, shell, writable root
- AppArmor asked for: EKS node OSes (AL2023, Bottlerocket) use SELinux, NOT AppArmor. PSS `restricted` already enforces seccomp `RuntimeDefault`

## Decision

**NetworkPolicy** (VPC CNI enforces, eBPF):

| Policy | Pods | Ingress | Egress |
| --- | --- | --- | --- |
| `default-deny` | ALL in `app` | NONE | NONE |
| `web` | web | public subnets (ALB) -> :4000 | DNS, api :3000 |
| `api` | api | web -> :3000 | DNS, database subnets :5432 |

- CIDRs from Terraform (`network` -> `platform` -> root app) - NO IPs in Git
- `default-deny` lives in api chart - api syncs first (wave 0)

**Bottlerocket** on Karpenter nodes (`bottlerocket@v1.70.0`, pinned like before):

| | AL2023 | Bottlerocket |
| --- | --- | --- |
| Root FS | writable | read-only, dm-verity |
| Shell / SSH / packages | yes | NO (admin container off) |
| SELinux | permissive | enforcing |
| Updates | dnf, drift | whole image swap |

Managed system nodes stay AL2023 - NOT in scope.

| Cost | Per hour | Per month |
| --- | --- | --- |
| NetworkPolicy (VPC CNI built-in) | $0 | $0 |
| Bottlerocket AMI | $0 | $0 |
| Extra 4 GiB gp3 OS disk per node (data disk 20 GiB as before) | ~$0.0004 | ~$0.32 |

## Consequences

- New pod in `app` gets NO traffic until its policy allows it - deliberate
- Smoke test checks policies & Bottlerocket, site check proves CloudFront -> web -> api -> RDS still flows - broken allowlist fails apply job
- Bottlerocket needs 2 volumes (OS, data) - set explicitly, Terraform test guards it
- Debug: NO SSH - `kubectl debug node/...` or SSM control container
- AppArmor NOT used - NOT available on EKS node OSes. SELinux + seccomp + PSS cover same ground
