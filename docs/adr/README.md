# Architecture Decision Records

Short documents that capture an important decision: context, the decision itself and its consequences. Decisions are not edited after acceptance - a new ADR supersedes the old one.

| ADR | Title | Status |
| --- | ----- | ------ |
| [0001](0001-record-architecture-decisions.md) | Record architecture decisions | Accepted |
| [0002](0002-applications-kept-as-delivered.md) | Applications are kept as delivered | Accepted |
| [0003](0003-branching-strategy.md) | Branching strategy: GitFlow-lite | Accepted |
| [0004](0004-gitops-and-image-promotion.md) | GitOps deploy & image promotion | Accepted |
| [0005](0005-cost-optimized-single-environment.md) | Cost-optimized single environment | Accepted |
| [0006](0006-security-scanning.md) | Security scanning & accepted risks | Accepted |
| [0007](0007-terragrunt-for-live-layers.md) | Terragrunt for live layers | Accepted |
| [0008](0008-ansible-for-bootstrap-and-smoke-tests.md) | Ansible for bootstrap & smoke tests | Accepted |
| [0009](0009-autoscaling-karpenter-and-hpa.md) | Autoscaling: Karpenter & HPA | Accepted |
| [0010](0010-ci-roles-by-oidc-subject.md) | CI roles by OIDC subject | Accepted |
| [0011](0011-cluster-hardening.md) | Cluster hardening: NetworkPolicy & Bottlerocket | Accepted |
| [0012](0012-signed-images-admission.md) | Signed images admission: cosign & Kyverno | Accepted |
| [0013](0013-runtime-security.md) | Runtime security: Falco, kube-bench, live ZAP | Accepted |
| [0014](0014-gitops-for-add-ons.md) | GitOps for add-ons, Grafana, Policy Reporter, local k3d | Accepted |
| [0015](0015-database-backups.md) | Database backups: AWS Backup & restore drill | Accepted |
| [0016](0016-resilience-tests-and-non-goals.md) | Resilience tests & deliberate non-goals | Accepted |

New ADR: copy [template.md](template.md), next number, PR title `docs(adr): ...`.
