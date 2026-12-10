# Architecture

User -> CloudFront (HTTPS) -> ALB (ONLY CloudFront prefix list + secret header) -> web -> api -> RDS PostgreSQL

| Tier | Service | Notes |
| --- | --- | --- |
| Frontend | `web` (Express + Jade), :4000 | Calls `API_HOST/api/status` on every request |
| Backend | `api` (Express), :3000 | `GET /api/status` - time from database |
| Database | RDS PostgreSQL 17 | `db.t4g.micro`, 20 GB gp3, encrypted, password from AWS (Secrets Manager) |

## Terraform layers

Modules in `terraform/modules/`, roots in `terraform/live/<env>/<layer>`. Own S3 state per layer. Terragrunt ([ADR-0007](adr/0007-terragrunt-for-live-layers.md)): `root.hcl` generates backend & AWS provider, `dependency` blocks pass outputs, `run --all` applies in graph order (destroy reversed).

```
global -> eks, monitoring
network -> eks -> database, edge -> platform, monitoring
```

| Layer | Resources |
| --- | --- |
| `global` | GitHub OIDC CI roles (apply, plan, audit), S3 account Block Public Access, SNS alerts, budget, AWS Backup vault & daily plan (tag `Backup=daily`). NEVER destroyed, ~$0 |
| `network` | VPC, public / app / database subnets in 2 AZs, fck-nat, default SG deny-all |
| `eks` | EKS 1.36, 2 SPOT system nodes (managed group), add-ons: VPC CNI (NetworkPolicy), CoreDNS, kube-proxy, Pod Identity, metrics-server, EBS CSI, CloudWatch |
| `database` | RDS (tag `Backup=daily`), parameter group, SG, log groups |
| `edge` | CloudFront (security headers), ALB, target group (health check 5s x 2), SGs |
| `platform` | ArgoCD, Pod Identity roles (LB Controller, External Secrets, Karpenter, Grafana), Karpenter IAM & SQS interruption queue, root Application with environment data for apps & add-ons ([ADR-0014](adr/0014-gitops-for-add-ons.md)) |
| `monitoring` | 13 CloudWatch alarms -> SNS -> email (incl. Falco via log metric filter) |

## Kubernetes

- Terraform installs ArgoCD + root app (`k8s/argocd/apps/`). Registry, DB endpoint, secret & target group ARNs, cluster & VPC data come from Terraform - NO IDs in Git
- ArgoCD owns ALL add-ons ([ADR-0014](adr/0014-gitops-for-add-ons.md)), each an Application (upstream chart + `k8s/addons/<name>/values.yaml`, or own chart there)

| Wave | Applications |
| --- | --- |
| -4 | aws-load-balancer-controller |
| -3 | external-secrets, reloader, karpenter, kyverno, falco, grafana, grafana-dashboards |
| -2 | karpenter-nodes (NodePool & EC2NodeClass), admission-policies, pod-security (Kyverno PSS restricted, Audit), policy-reporter, secret-store |
| 0 / 1 | api / web |

- Auto-sync, prune, self-heal. AppProjects: `devops-home-lab` (apps) & `platform` (add-ons) limit repos, namespaces, kinds
- HPA 2-6 replicas per app (CPU 70%) on DIFFERENT nodes (`DoNotSchedule`) + PDB. Pods leave dead node after 30s - SPOT interruption doesn't drop site, chaos drill proves it ([ADR-0016](adr/0016-resilience-tests-and-non-goals.md))
- App pods ONLY on Karpenter spot nodes (`nodeSelector` from root app). Managed nodes = system: ArgoCD, controllers, Karpenter itself
- Karpenter: NodePool `apps` (t/c/m, 2-4 vCPU, spot, max 8 vCPU total), consolidation after 1m, SQS interruption queue - drains node BEFORE spot reclaim
- Destroy: `ansible/pre-destroy.yml` deletes Applications by wave, reverse - Karpenter nodes gone BEFORE Karpenter. Backup first (`ansible/backup.yml`)
- PSS `restricted`, UID 10001, read-only FS, NO capabilities, NO ServiceAccount token
- NetworkPolicy: namespace default-deny (in & out), allow ONLY ALB (public subnets) -> web -> api -> RDS (database subnets :5432) & DNS ([ADR-0011](adr/0011-cluster-hardening.md))
- Karpenter nodes: Bottlerocket - read-only OS, NO shell/SSH, SELinux enforcing

## Security

| Area | How |
| --- | --- |
| Credentials | NONE static: GitHub -> AWS via OIDC, pods -> AWS via Pod Identity |
| CI roles | By OIDC subject ([ADR-0010](adr/0010-ci-roles-by-oidc-subject.md)): `plan` read-only (any branch), `apply` admin ONLY via environment `prod` (reviewers, `main`) or `nightly` (`develop`), `audit` SecurityAudit (Prowler) |
| Account audit | Prowler CIS 7.0 weekly - report artifact & summary |
| Runtime | Falco (modern eBPF) on every node -> Container Insights -> metric filter -> alarm -> email ([ADR-0013](adr/0013-runtime-security.md)) |
| Live checks after apply | kube-bench CIS EKS 1.8 & OWASP ZAP baseline on CloudFront URL - report ONLY |
| Account guardrails | S3 Block Public Access on account level - NO bucket can go public |
| Secrets | RDS password by AWS -> External Secrets -> Secret. Reloader restarts on rotation |
| Network | ALB ONLY from CloudFront, RDS ONLY from EKS, nodes & DB private. Pods: default-deny NetworkPolicy + allowlist |
| Supply chain | Actions pinned by SHA, images by digest, provenance & SBOM, cosign keyless signature, Renovate |
| Admission | `app` namespace: images ONLY from our GHCR repo (ValidatingAdmissionPolicy) & signed by CI on `release/*` / `hotfix/*` (Kyverno) - [ADR-0012](adr/0012-signed-images-admission.md) |
| Pipeline | [ADR-0006](adr/0006-security-scanning.md) |

## Observability

- Grafana (port-forward ONLY) reads CloudWatch via Pod Identity - dashboard `k8s/addons/grafana-dashboards/dashboards/overview.json`: site, cluster, DB, Falco, logs
- Policy Reporter UI: Kyverno & PSS reports per namespace
- Logs: containers (Container Insights) & RDS -> CloudWatch, 7 days
- Metrics: Container Insights, ALB, RDS
- Alarms: site down, 5xx (app & ALB), p95 latency, pods < 4, failed nodes, node CPU & memory, DB CPU, storage, memory, connections, Falco alert

## Cost

~160 USD/month if left running. Ephemeral: on demand, destroyed nightly ([ADR-0005](adr/0005-cost-optimized-single-environment.md)).

| Component | Choice | ~ USD/month |
| --- | --- | --- |
| EKS control plane | - | 73 |
| Nodes - system | 2 x t3.medium SPOT (managed group) | 20 |
| Nodes - apps | 1-2 x t3a/t3.medium SPOT via Karpenter, max 8 vCPU | 8-20 (burst up to ~40) |
| Karpenter queue & events | SQS (~130k requests, free tier), EventBridge AWS events | 0 |
| NAT | fck-nat t4g.nano (vs ~$33 NAT Gateway) | 7 |
| ALB | 1 | 23 |
| HTTPS | CloudFront default certificate - NO domain | 0 |
| RDS | db.t4g.micro single-AZ | 15 |
| Logs, metrics, alarms | 7 days retention | ~10 |
| Grafana queries | GetMetricData, ONLY while dashboard open | ~0-1.5 |
| Backups | Snapshots in AWS Backup, 7 days, survive destroy | ~0.10-0.20 |

## AWS setup

`make bootstrap` ONCE ([ansible/bootstrap.yml](../ansible/bootstrap.yml)), then Infrastructure workflow, then `make smoke` ([ansible/smoke.yml](../ansible/smoke.yml)) - CI runs it after apply.

- State bucket `devops-home-lab-tfstate-<account-id>` from `TF_STATE_BUCKET` (`terraform/live/root.hcl`) - NO account data in Git
- Repo variables: `AWS_APPLY_ROLE_ARN`, `AWS_PLAN_ROLE_ARN`, `AWS_AUDIT_ROLE_ARN`, `TF_STATE_BUCKET`, `ADMIN_PRINCIPAL_ARNS` (kubectl access)
- Environment `nightly` (`develop` ONLY, NO reviewers) - nightly destroy assumes apply role through it

## Local - k3d

`make local-up` ([ansible/local.yml](../ansible/local.yml)): k3d (1 server + 2 agents, rootless Docker OK) -> git-daemon mirror in k3d network gets working-tree snapshot (dangling commit, NO branch touched) -> ArgoCD (SAME values as AWS) -> root app with [k8s/local/apps-values.yaml](../k8s/local/apps-values.yaml) -> waits ALL apps Healthy -> site on http://localhost:8080.

| Differs from AWS | Why |
| --- | --- |
| NO LB Controller, Karpenter, SecretStore | AWS-only. Traefik Ingress, k3d agents, plain Secret instead |
| NO Falco | Rootless Docker - NO eBPF |
| Postgres in `local-db` | Stand-in for RDS |
| Grafana has NO CloudWatch access | NO AWS credentials - dashboards render empty |
