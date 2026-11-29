> ### ⚠️ Disclaimer
>
> This is a pet project based on a DevOps interview task: build infrastructure and CI/CD for two applications (`api` & `web`) delivered by "developers". The applications are **intentionally poor** (outdated & vulnerable dependencies, lint errors, no tests, bugs). The goal is not to fix the code, but to build processes that **detect and report** every problem.
>
> Infrastructure is a minimal & cost-optimized "production" environment on AWS: it imitates a real setup, but every component is the cheapest option that still does the job. All trade-offs are intentional and documented below.

---

# 🏗️ Three-Tier Architecture on AWS

[![CI - API](https://github.com/thejondaw/devops-pet-project/actions/workflows/ci-api.yaml/badge.svg)](https://github.com/thejondaw/devops-pet-project/actions/workflows/ci-api.yaml)
[![CI - WEB](https://github.com/thejondaw/devops-pet-project/actions/workflows/ci-web.yaml/badge.svg)](https://github.com/thejondaw/devops-pet-project/actions/workflows/ci-web.yaml)
[![Helm](https://github.com/thejondaw/devops-pet-project/actions/workflows/helm.yaml/badge.svg)](https://github.com/thejondaw/devops-pet-project/actions/workflows/helm.yaml)
[![Infrastructure](https://github.com/thejondaw/devops-pet-project/actions/workflows/infrastructure.yaml/badge.svg)](https://github.com/thejondaw/devops-pet-project/actions/workflows/infrastructure.yaml)
[![Security](https://github.com/thejondaw/devops-pet-project/actions/workflows/security.yaml/badge.svg)](https://github.com/thejondaw/devops-pet-project/actions/workflows/security.yaml)

Web frontend -> API backend -> PostgreSQL, running on Amazon EKS. Infrastructure as Code (Terraform), GitOps (ArgoCD), CI with security scanning (GitHub Actions + Trivy), monitoring & alerting (CloudWatch).

**Request path:** User -> **CloudFront** (HTTPS) -> **ALB** (accepts only CloudFront IPs with secret header) -> **web** pods -> **api** pods -> **RDS PostgreSQL**

1. **Frontend Tier (Web Service)**
   - Renders page, calls API on every request
   - Environment Variables:
     - `PORT`: 4000
     - `API_HOST`: `http://api` (Kubernetes Service)

2. **Backend Tier (API Service)**
   - `/api/status` - queries current time from database
   - Environment Variables:
     - `PORT`: 3000
     - `DBHOST`, `DBPORT`, `DB` - from Terraform outputs (through ArgoCD)
     - `DBUSER`, `DBPASS` - from AWS Secrets Manager (through External Secrets)

3. **Database Tier (PostgreSQL)**
   - RDS PostgreSQL 17 on `db.t4g.micro`, 20 GB gp3, encrypted
   - Master password is generated & stored by AWS in Secrets Manager (nobody knows it)
   - 7 days of automated backups
   - Reachable only from EKS security group

## 🔄 CI/CD Pipeline

```mermaid
flowchart LR
    Dev([Developer]) --> |git push| CI

    subgraph CI ["GitHub Actions - CI"]
        Lint[ESLint & Prettier] --> Test[Jest] --> Build[Docker Build] --> Scan[Trivy Scan] --> Smoke[Smoke Test] --> Push[Push to ECR]
    end

    Push --> Bump[Commit image tag<br/>to Helm values]
    Bump --> Git[(Git)]
    Git --> |watches| Argo[ArgoCD]
    Argo --> |sync| EKS[EKS Cluster]
    EKS --> Verify[Verify rollout<br/>& public URL]
```

### 🔨 Continuous Integration

Reusable workflow `app-ci.yaml` is called by `ci-api.yaml` & `ci-web.yaml` (path filters - only the changed app is built):

| Stage          | What it does                                                                                    |
| -------------- | ----------------------------------------------------------------------------------------------- |
| **Lint**       | ESLint (airbnb) & Prettier check                                                                |
| **Test**       | Jest (`--passWithNoTests` - applications have no tests yet)                                     |
| **Build**      | Docker Buildx with GitHub Actions cache                                                         |
| **Scan**       | Trivy - full vulnerability report in job log & job summary                                      |
| **Smoke test** | Run the built image: app starts & answers on its port, stops on SIGTERM                         |
| **Push**       | ECR via OIDC (no AWS keys in GitHub), tag = commit SHA, immutable tags                          |
| **Deploy**     | Commit new image tag to `helm/charts/<app>/values.yaml` - ArgoCD does the rest                  |
| **Verify**     | Wait until ArgoCD rolls out the new image, check public URL (full chain web -> api -> database) |

Pull requests: lint, test, build & scan only. Push & deploy - only from `master`.

> **`strict` mode.** Workflow input `strict: true` makes lint errors, fixable CRITICAL vulnerabilities, failed smoke test & failed deployment verification **block** the pipeline. Both applications are called with `strict: false`: the task is to keep the code as-is, so CI **finds and reports everything, but blocks nothing**. In a real team this switch is flipped to `true`.

Other workflows:

- **Helm** - `helm lint --strict`, `helm template` & [kubeconform](https://github.com/yannh/kubeconform) validation against Kubernetes 1.36 & CRD schemas (ArgoCD, External Secrets, TargetGroupBinding)
- **Infrastructure** - `terraform fmt`, `terraform test` (mocked providers), TFLint (AWS ruleset) & `validate` on PRs; manual `apply` / `destroy` of all layers in correct order; **nightly destroy** at 22:00 UTC if environment is up (disable: repository variable `NIGHTLY_DESTROY = false`)
- **Security** - Trivy scan of the whole repository: **secrets** in code (blocks - leaked credential is never acceptable) & **misconfigurations** in Terraform, Helm charts, Dockerfiles (report). **SonarQube Cloud** - static code analysis of applications: bugs, code smells, security hotspots (report, quality gate is not awaited). Weekly run catches new rules

All GitHub Actions are pinned to commit SHA, Docker base images - to digest. [Renovate](https://docs.renovatebot.com/) (`.github/renovate.json`) opens weekly PRs for Actions, base images, Terraform providers & modules, Helm charts and CI tools. Application npm dependencies are intentionally not updated.

### 🚀 Continuous Delivery (GitOps)

- Terraform installs ArgoCD and creates the root Application `apps` (app-of-apps pattern, `k8s/argocd/apps/`)
- Infrastructure values (ECR URLs, DB endpoint, secret ARN, target group ARN) are passed from Terraform outputs to ArgoCD - no hardcoded IDs in Git
- `api` is deployed before `web` (sync waves), auto-sync with prune & self-heal
- Applications live in AppProject `devops-pet-project`: only this repository, only `app` namespace, only resource kinds used by charts
- High availability: 2 replicas per app, spread across AZs & nodes, PodDisruptionBudget (SPOT interruption doesn't take the site down)
- Destroy order is safe: finalizers remove applications while controllers are still running

## 🏗️ Infrastructure

Terraform is split into **reusable modules** (`terraform/modules/`) and **root modules** (`terraform/live/`). Every layer has its own state in S3 and reads outputs of previous layers.

| Layer        | Resources                                                                                                                                                                    |
| ------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `global`     | ECR repositories, GitHub OIDC role, SNS alerts topic, AWS Budget - shared, never destroyed with environment                                                                  |
| `network`    | VPC, subnets (public / app / database) in **2 AZs**, fck-nat instance                                                                                                        |
| `eks`        | EKS 1.36, SPOT node group (2 AZs, 2 instance types), add-ons: VPC CNI (network policy), CoreDNS, kube-proxy, Pod Identity, metrics-server, EBS CSI, CloudWatch Observability |
| `database`   | RDS PostgreSQL, parameter group, security group                                                                                                                              |
| `edge`       | CloudFront (HTTPS), ALB, target group, security groups                                                                                                                       |
| `platform`   | ArgoCD, AWS Load Balancer Controller, External Secrets Operator, Reloader, root ArgoCD Application                                                                           |
| `monitoring` | CloudWatch alarms                                                                                                                                                            |

### 🔐 Security

- **No static credentials:** GitHub -> AWS via OIDC, pods -> AWS via EKS Pod Identity
- **Secrets:** RDS password is generated by AWS, synced to Kubernetes by External Secrets, pods are restarted on rotation (Reloader)
- **Network:** ALB accepts only CloudFront (managed prefix list + secret header), RDS - only EKS, private subnets for nodes & database
- **Kubernetes:** Pod Security Standards `restricted`, NetworkPolicy (only `web` can reach `api`), non-root containers, read-only root filesystem, all capabilities dropped, no ServiceAccount token, ArgoCD AppProject
- **Images:** minimal runtime (no npm/yarn), `tini` as PID 1 (graceful shutdown), ECR scan on push, Trivy in CI
- **EKS access:** explicit access entries only (no hidden creator admin, no `aws-auth` ConfigMap), audit logs enabled
- **Repository:** secret scanning, IaC misconfiguration scanning

### 📈 Observability

- **Logs:** container logs -> CloudWatch Logs (Container Insights, 7 days retention)
- **Metrics:** Container Insights (cluster, nodes, pods), ALB & RDS metrics
- **Alerts:** 12 CloudWatch alarms -> SNS -> email (alarm & recovery):

| Area        | Alarms                                                                     |
| ----------- | -------------------------------------------------------------------------- |
| Application | Site down (no healthy targets), 5xx from app, 5xx from ALB, p95 latency    |
| Kubernetes  | Running pods in `app` namespace (< 4), failed nodes, node CPU, node memory |
| Database    | CPU, free storage, freeable memory, connections count                      |

### 💰 Cost Optimization

| Component                      | Choice                                                | ~ USD/month   |
| ------------------------------ | ----------------------------------------------------- | ------------- |
| EKS control plane              | -                                                     | 73            |
| Nodes                          | 2 x t3.medium **SPOT**                                | 20            |
| NAT                            | **fck-nat** t4g.nano instead of NAT Gateway (~$33)    | 7             |
| ALB                            | 1 shared ALB                                          | 23            |
| HTTPS                          | **CloudFront** default certificate - no domain needed | 0 (free tier) |
| RDS                            | db.t4g.micro, single-AZ, gp3                          | 15            |
| Logs, metrics, alarms, secrets | Basic Container Insights, 7 days retention            | ~10           |
| **Total**                      |                                                       | **~150**      |

Environment can be fully destroyed and recreated (`global` layer is kept): running it only for a demo costs a few dollars per day. Nightly destroy guarantees that a forgotten environment doesn't run for a month.

### ⚖️ Conscious Trade-offs

| Decision                                         | Why                                         | Production alternative                                                          |
| ------------------------------------------------ | ------------------------------------------- | ------------------------------------------------------------------------------- |
| CloudFront -> ALB over HTTP                      | TLS certificate for ALB requires own domain | Route53 domain + ACM certificate on ALB                                         |
| URL `*.cloudfront.net` changes on recreation     | No domain                                   | Route53 + alias record                                                          |
| One NAT instance                                 | Cost                                        | NAT per AZ                                                                      |
| Single-AZ RDS                                    | Cost (Multi-AZ doubles price)               | `multi_az = true`                                                               |
| No TLS between API and RDS (`rds.force_ssl = 0`) | Application doesn't support TLS             | Fix app, enable `force_ssl`                                                     |
| SPOT nodes                                       | Cost (~70% cheaper)                         | On-Demand or mixed node groups                                                  |
| CI role with `AdministratorAccess`               | Simplicity for single-person project        | Separate least-privilege roles for plan / apply / ECR push                      |
| One environment (`prod`)                         | Cost                                        | `dev` / `stage` / `prod` - layout already supports it (`terraform/live/<env>/`) |
| EKS API endpoint is public                       | GitHub-hosted runners deploy & verify       | Private endpoint + self-hosted runners in VPC                                   |
| No WAF on CloudFront                             | Cost (~$6+/month)                           | AWS WAF with managed rule groups                                                |

<div align="center">
  <img src="https://raw.githubusercontent.com/andreasbm/readme/master/assets/lines/rainbow.png">
</div>

## 📋 Implementation Progress

### 🔄 CI Pipeline

- [x] Lint & format check
- [x] Test stage
- [x] Container builds (cached)
- [x] Vulnerability scanning & reports
- [x] Keyless push to registry (OIDC)
- [x] GitOps image tag update
- [x] Container smoke test
- [x] Deployment verification
- [x] Secret & misconfiguration scanning
- [x] Dependency updates (Renovate)
- [x] Static code analysis (SonarQube)

### 🏗️ AWS Infrastructure

- [x] VPC & networking (2 AZs)
- [x] EKS cluster & add-ons
- [x] RDS PostgreSQL
- [x] HTTPS entrypoint (CloudFront)
- [x] Remote state with locking
- [x] Module tests (`terraform test`)
- [x] Nightly destroy (ephemeral environment)

### ⚡ Platform Services

- [x] GitOps (ArgoCD)
- [x] Ingress (AWS Load Balancer Controller)
- [x] Secrets management (External Secrets + Secrets Manager)
- [x] Logs & metrics (CloudWatch Container Insights)
- [x] Alerting (CloudWatch alarms + SNS)
- [x] ArgoCD AppProject

### 🚀 Applications

- [x] API service deployment
- [x] Web UI deployment
- [x] High availability (2 replicas, PodDisruptionBudget, spread across AZs)

## 📁 Project Structure

```
devops-pet-project/
├── .github/workflows/          # CI/CD pipelines
│   ├── app-ci.yaml             # Reusable: lint -> test -> build -> scan -> push -> GitOps
│   ├── ci-api.yaml             # API pipeline
│   ├── ci-web.yaml             # Web pipeline
│   ├── helm.yaml               # Helm lint & kubeconform
│   ├── infrastructure.yaml     # Terraform checks & tests, apply, destroy, nightly destroy
│   └── security.yaml           # Secret & misconfiguration scan
├── .github/renovate.json       # Dependency updates
├── sonar-project.properties    # SonarQube Cloud project
├── apps/                       # Application source code (kept as delivered)
│   ├── api/                    # Backend service
│   └── web/                    # Frontend application
├── helm/charts/                # Helm charts of applications
│   ├── api/                    # Deployment, Service, PDB, ExternalSecret, NetworkPolicy
│   └── web/                    # Deployment, Service, PDB, TargetGroupBinding, NetworkPolicy
├── k8s/argocd/apps/            # ArgoCD app-of-apps & AppProject (created by Terraform)
├── terraform/                  # Infrastructure as Code
│   ├── modules/                # Reusable modules (no backend/provider), tests/ in each
│   │   ├── network/            # VPC, subnets, NAT instance
│   │   ├── eks/                # EKS cluster, node group, add-ons
│   │   ├── database/           # RDS PostgreSQL
│   │   ├── edge/               # CloudFront (HTTPS) -> ALB -> target group
│   │   ├── platform/           # ArgoCD, AWS LB Controller, External Secrets
│   │   └── monitoring/         # CloudWatch alarms
│   └── live/                   # Root modules - "terraform apply" runs here
│       ├── global/             # Shared: ECR, GitHub OIDC, alerts (SNS), budget
│       └── prod/               # Environment: network -> eks -> database -> edge -> platform -> monitoring
├── docs/                       # Operations & local development guides
├── diagram.mmd                 # Architecture diagram (Mermaid)
└── Makefile                    # Terraform shortcuts
```

## 🛠️ Getting Started

### Prerequisites

- AWS account & CLI, Terraform >= 1.10, kubectl
- S3 bucket for Terraform state (`state_bucket` in `terraform.tfvars`)

### 1. Global layer (once, locally)

Set `alert_email` in `terraform/live/global/terraform.tfvars`, then:

```shell
make apply-global          # ECR, GitHub OIDC, alerts (SNS), budget
```

Confirm SNS subscription in email. Add output `github_actions_role_arn` as repository variable `AWS_ROLE_ARN` (Settings -> Secrets and variables -> Actions -> Variables).

To use `kubectl` (or `make apply`) locally, add your IAM user/role ARN to `admin_principal_arns` in `terraform/live/prod/eks/terraform.tfvars` - GitHub Actions role is the only admin by default.

SonarQube Cloud: import repository on [sonarcloud.io](https://sonarcloud.io), turn off **Automatic Analysis** (Administration -> Analysis Method - CI-based analysis is used) and add repository secret `SONAR_TOKEN`. Without token the scan is skipped.

Optional: install [Renovate GitHub App](https://github.com/apps/renovate) for dependency update PRs.

### 2. Environment

GitHub Actions -> **Infrastructure** -> Run workflow (`apply`), or locally:

```shell
make apply ENV=prod        # network -> eks -> database -> edge -> platform -> monitoring
```

### 3. Applications

GitHub Actions -> **CI - API** and **CI - WEB** -> Run workflow. Images are pushed to ECR, ArgoCD deploys them (until then pods are in `ImagePullBackOff` - expected).

### 4. Open

```shell
terraform -chdir=terraform/live/prod/edge output url
```

### Destroy

```shell
make destroy ENV=prod      # monitoring -> platform -> edge -> database -> eks -> network
```

## 📚 Documentation

- [Operations Guide](docs/README.md) - cluster access, ArgoCD, logs, alarms, troubleshooting
- [Local Development](docs/tests.md) - run applications & PostgreSQL locally

<div align="center">
  <img src="https://raw.githubusercontent.com/andreasbm/readme/master/assets/lines/rainbow.png">
</div>
