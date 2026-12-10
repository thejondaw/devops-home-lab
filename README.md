# devops-home-lab

[![CI](https://github.com/thejondaw/devops-home-lab/actions/workflows/ci.yaml/badge.svg?branch=develop)](https://github.com/thejondaw/devops-home-lab/actions/workflows/ci.yaml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/thejondaw/devops-home-lab/badge)](https://scorecard.dev/viewer/?uri=github.com/thejondaw/devops-home-lab)
[![Release](https://img.shields.io/github/v/release/thejondaw/devops-home-lab?sort=semver)](https://github.com/thejondaw/devops-home-lab/releases)

Production-style platform for a three-tier Node.js app on AWS EKS - built & run like a company repo: GitOps, DevSecOps, ephemeral infrastructure, every decision recorded.

> The apps (`web` -> `api` -> PostgreSQL) are **intentionally bad** and kept as delivered ([ADR-0002](docs/adr/0002-applications-kept-as-delivered.md)). The platform's job is to ship, protect & observe them - and report their problems, NEVER silently fix them.

## Highlights

| Area | What | Where to look |
| --- | --- | --- |
| Infrastructure as Code | 6 tested Terraform modules, Terragrunt drives layers in dependency order | [terraform/](terraform/), [ADR-0007](docs/adr/0007-terragrunt-for-live-layers.md) |
| GitOps | ArgoCD manages apps AND all 13 add-ons, NO infrastructure IDs in Git - Terraform passes them | [k8s/argocd/](k8s/argocd/), [ADR-0004](docs/adr/0004-gitops-and-image-promotion.md), [ADR-0014](docs/adr/0014-gitops-for-add-ons.md) |
| Release flow | GitFlow-lite, rc image promoted to release - NOT rebuilt, automatic tag & GitHub Release | [release.yaml](.github/workflows/release.yaml), [ADR-0003](docs/adr/0003-branching-strategy.md) |
| Zero static keys | GitHub -> AWS via OIDC, 3 CI roles split by OIDC subject, pods via Pod Identity | [global layer](terraform/live/global/main.tf), [ADR-0010](docs/adr/0010-ci-roles-by-oidc-subject.md) |
| Supply chain | Images signed keyless (cosign), cluster admits ONLY our signed release images | [ADR-0012](docs/adr/0012-signed-images-admission.md) |
| Runtime security | Falco on every node -> CloudWatch alarm -> email, default-deny NetworkPolicy, Bottlerocket nodes | [ADR-0011](docs/adr/0011-cluster-hardening.md), [ADR-0013](docs/adr/0013-runtime-security.md) |
| Autoscaling | HPA 2-6 pods, Karpenter spot nodes with interruption handling | [ADR-0009](docs/adr/0009-autoscaling-karpenter-and-hpa.md) |
| Resilience | Chaos drill under load: graceful & hard node loss - live AWS 98.6% / 99.45% good answers | [ansible/chaos.yml](ansible/chaos.yml), [ADR-0016](docs/adr/0016-resilience-tests-and-non-goals.md) |
| Backups | AWS Backup outlives nightly destroy, restore drill: backup -> new RDS -> `psql` from cluster -> delete (~25 min) | [ADR-0015](docs/adr/0015-database-backups.md) |
| Observability | Grafana on CloudWatch, dashboards as code, Policy Reporter UI | [k8s/addons/](k8s/addons/), [ADR-0014](docs/adr/0014-gitops-for-add-ons.md) |
| Local loop | Same GitOps on k3d, $0 - ArgoCD syncs uncommitted working tree | [k8s/local/](k8s/local/), [ansible/local.yml](ansible/local.yml) |
| Cost | ~$0.22/hour while up, $0 down, destroyed nightly | [ADR-0005](docs/adr/0005-cost-optimized-single-environment.md) |
| Verification | Smoke test after every apply: site works, locked down, ALL 16 ArgoCD apps healthy, Grafana reads CloudWatch. Opt-in `resilience`: chaos & restore drills | [ansible/smoke.yml](ansible/smoke.yml) |

## Architecture

![Architecture](docs/diagrams/architecture.png)

```
User -> CloudFront (HTTPS) -> ALB (ONLY CloudFront) -> web -> api -> RDS PostgreSQL
```

Details: [docs/architecture.md](docs/architecture.md)

## Stack

| Layer | Tools |
| --- | --- |
| Cloud | AWS: VPC, EKS, RDS, CloudFront, ALB, Secrets Manager, CloudWatch, SNS, Backup |
| Infrastructure | Terraform, Terragrunt, Ansible, k3d (local) |
| Kubernetes | EKS, Helm, ArgoCD, Karpenter, HPA, External Secrets, Reloader, Bottlerocket |
| CI/CD | GitHub Actions, GHCR, Renovate |
| Security | cosign, Kyverno, ValidatingAdmissionPolicy, Falco, Trivy, Checkov, gitleaks, CodeQL, Semgrep, OWASP ZAP, Prowler, kube-bench |
| Observability | CloudWatch Container Insights, 13 alarms -> email, Grafana, Policy Reporter |
| Testing | Terraform test, k6 load, chaos drill, restore drill |

## DevSecOps

Every stage has its own check. Platform findings **block**, app findings **report** ([ADR-0006](docs/adr/0006-security-scanning.md)).

| Stage | Checks | Mode |
| --- | --- | --- |
| Commit & PR | gitleaks, Conventional Commits title | block |
| Code | CodeQL, Semgrep, SonarQube, npm audit, Dependency Review | report |
| IaC & manifests | Checkov, Trivy, TFLint, kubeconform, kube-linter, hadolint, actionlint, zizmor, ansible-lint | block |
| Image | Trivy scan, SBOM & provenance attestations, cosign signature | report + sign |
| Admission | ONLY images from own registry, signed by release CI | block |
| Runtime | NetworkPolicy default-deny, Pod Security `restricted`, read-only FS, Falco | block / alert |
| Live | Smoke test, OWASP ZAP baseline, kube-bench CIS EKS | block / report |
| Account | Prowler CIS AWS weekly, account-level S3 Block Public Access | report |

## Delivery

![Delivery](docs/diagrams/delivery.png)

| Branch | From | Into | Images |
| --- | --- | --- | --- |
| `feature/*`, `fix/*` | `develop` | `develop` (squash) | `dev-<sha>` |
| `release/x.y.z` | `develop` | `main` (merge commit) | `x.y.z-rc.<sha>` |
| `hotfix/x.y.z` | `main` | `main` (merge commit) | `x.y.z-rc.<sha>` |

Merge into `main` -> rc image promoted to `x.y.z`, tag, GitHub Release, back-merge PR. ArgoCD deploys `main`.

## Decisions

Each significant choice is an [ADR](docs/adr/) - context, decision with price table, consequences.

| ADR | Decision |
| --- | --- |
| [0004](docs/adr/0004-gitops-and-image-promotion.md) | GitOps deploy & image promotion |
| [0005](docs/adr/0005-cost-optimized-single-environment.md) | Cost-optimized single environment |
| [0007](docs/adr/0007-terragrunt-for-live-layers.md) | Terragrunt for live layers |
| [0009](docs/adr/0009-autoscaling-karpenter-and-hpa.md) | Karpenter & HPA |
| [0010](docs/adr/0010-ci-roles-by-oidc-subject.md) | CI roles by OIDC subject |
| [0012](docs/adr/0012-signed-images-admission.md) | Signed images admission |
| [0014](docs/adr/0014-gitops-for-add-ons.md) | GitOps for add-ons, Grafana, local k3d |
| [0015](docs/adr/0015-database-backups.md) | Database backups & restore drill |
| [0016](docs/adr/0016-resilience-tests-and-non-goals.md) | Resilience tests & deliberate non-goals (canary, Multi-AZ, public API) |
| [All 16](docs/adr/) | |

## Cost

| While up | Destroyed | Safety net |
| --- | --- | --- |
| ~$0.22/hour (burst ~$0.27) | $0 (state bucket & alerts ~cents) | Nightly destroy 08:00 UTC, AWS budget alert |

Breakdown: [docs/architecture.md#cost](docs/architecture.md#cost)

## Repository map

```
apps/                 api & web - kept as delivered
helm/charts/          App charts
k8s/argocd/           ArgoCD values, app of apps, AppProjects
k8s/addons/           Add-on values & own charts (NodePool, policies, dashboards)
k8s/local/            k3d cluster, local Postgres, git mirror
terraform/modules/    Tested modules: network, eks, database, edge, platform, monitoring
terraform/live/       Terragrunt: root.hcl, global, prod/<layer>
ansible/              Bootstrap, smoke, kube-bench, pre-destroy, local k3d, chaos, backup & restore
tests/load/           k6 load script
.github/workflows/    CI, release, infrastructure, security scans
.github/actions/      Shared tool installer, IaC setup
.config/              Linter & scanner configs
docs/                 Architecture, ADRs, diagrams
```

---

## Getting started

Prerequisites: `git`, `make`, [Docker](https://docs.docker.com/engine/install/) with Compose, [mise](https://mise.jdx.dev/getting-started.html). Everything else is pinned in [.config/mise.toml](.config/mise.toml) - same versions as CI.

```shell
git clone https://github.com/thejondaw/devops-home-lab.git && cd devops-home-lab
mise trust && mise install   # Trust repo config once, then aws, gh, helm, k3d, kubectl, python, terraform, terragrunt
```

### Local - $0

```shell
make up        # web http://localhost:4000, api http://localhost:3000/api/status
make e2e       # stack + web -> api -> database check
make down
```

Full platform on k3d - ArgoCD, add-ons, apps from working tree (~10 min first time, ~6 GB RAM):

```shell
make local-up     # http://localhost:8080
make chaos        # load + node loss drill
make local-down
```

### AWS - ~35 min, ~$0.22/hour

1. IAM user with `AdministratorAccess` & access key - ONLY for one-time bootstrap. CI uses OIDC, NO keys.
2. Once per account (Ansible playbook, `make` installs Ansible into `.venv`):

   ```shell
   aws configure                                # Region us-east-2
   gh auth login
   make bootstrap-check                         # Dry run - plan ONLY
   make bootstrap ALERT_EMAIL=you@example.com   # State bucket, CI roles, budget, repo variables
   ```

3. GitHub -> Actions -> **Infrastructure** -> Run workflow on `main`:

   | Action | Result |
   | --- | --- |
   | `apply` | Approve deployment -> ~35 min -> smoke test -> summary with site URL & ArgoCD access |
   | `destroy` | Approve deployment. Also runs nightly |

## Commands

| Command | What |
| --- | --- |
| `make up` / `down` | Local stack start / stop & delete database |
| `make e2e` | Local stack + web -> api -> database check |
| `make check` | ALL checks CI runs |
| `make security` | Blocking scans: secrets, IaC, Dockerfiles, workflows |
| `make sast` | App code report (Semgrep, npm audit) |
| `make plan` | Plan ALL prod layers (AWS & `TF_STATE_BUCKET`) |
| `make bootstrap ALERT_EMAIL=` | One-time AWS setup (`bootstrap-check` - dry run) |
| `make smoke` | Live checks: site works & locked down |
| `make kube-bench` | CIS EKS benchmark on live cluster |
| `make local-up` / `local-sync` / `local-down` | k3d with ArgoCD & ALL add-ons from working tree |
| `make chaos` (`target=aws`) | Load + node loss drill, report in `chaos/` |
| `make backup` / `restore-test` | On-demand RDS backup / restore drill (AWS) |
| `make bump VERSION=x.y.z` | Version everywhere (release branch) |
| `make help` | All targets |

## URLs

| What | URL |
| --- | --- |
| Web (local) | http://localhost:4000 |
| API (local) | http://localhost:3000/api/status |
| Web (AWS) | `https://<id>.cloudfront.net` - Infrastructure workflow summary |
| ArgoCD (AWS) | https://localhost:8080 - port-forward command in workflow summary |
| Grafana (AWS) | http://localhost:3000 - port-forward command in workflow summary |
| Site (k3d) | http://localhost:8080 |
| ArgoCD / Grafana / Policy Reporter (k3d) | https://localhost:8081, http://localhost:3001, http://localhost:8082 - `make local-up` prints port-forwards |

## More

[Architecture](docs/architecture.md) · [ADRs](docs/adr/) · [Contributing](.github/CONTRIBUTING.md) · [Security policy](.github/SECURITY.md)
