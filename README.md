# devops-home-lab

[![CI](https://github.com/thejondaw/devops-home-lab/actions/workflows/ci.yaml/badge.svg?branch=develop)](https://github.com/thejondaw/devops-home-lab/actions/workflows/ci.yaml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/thejondaw/devops-home-lab/badge)](https://scorecard.dev/viewer/?uri=github.com/thejondaw/devops-home-lab)
[![Release](https://img.shields.io/github/v/release/thejondaw/devops-home-lab?sort=semver)](https://github.com/thejondaw/devops-home-lab/releases)

Three-tier Node.js app on AWS EKS: Terraform & Terragrunt, Ansible, ArgoCD, Helm, GitHub Actions with DevSecOps.
Apps are intentionally bad ([ADR-0002](docs/adr/0002-applications-kept-as-delivered.md)) - platform reports problems, NEVER fixes them.

## Start

### Local

Ubuntu / Debian:

```shell
sudo apt update && sudo apt install -y git make docker.io docker-compose-v2
sudo usermod -aG docker "$USER" && newgrp docker
git clone https://github.com/thejondaw/devops-home-lab.git && cd devops-home-lab
make up
```

macOS:

```shell
xcode-select --install
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install --cask docker && open -a Docker
git clone https://github.com/thejondaw/devops-home-lab.git && cd devops-home-lab
make up
```

### AWS

~$0.22/hour running (HPA burst up to ~$0.27), $0 destroyed.

1. Install `aws`, `terraform`, `terragrunt`, `gh`, Python 3.13 (Ansible - `make` installs it into `.venv`).

   Ubuntu / Debian:

   ```shell
   sudo apt install -y curl unzip gnupg lsb-release gh
   curl -sSfL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o awscliv2.zip && unzip -q awscliv2.zip && sudo ./aws/install
   curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp.gpg
   echo "deb [signed-by=/usr/share/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
   sudo apt update && sudo apt install -y terraform
   curl -sSfL https://github.com/gruntwork-io/terragrunt/releases/download/v1.2.4/terragrunt_linux_amd64 -o terragrunt && sudo install -m 755 terragrunt /usr/local/bin/
   ```

   macOS:

   ```shell
   brew install awscli gh hashicorp/tap/terraform terragrunt
   ```

2. AWS Console -> IAM -> Users -> Create user -> policy `AdministratorAccess` -> Security credentials -> Create access key (CLI).
3. Once per account:

   ```shell
   aws configure                                # Access key, region us-east-2
   gh auth login
   make bootstrap-check                         # Dry run: plan ONLY
   make bootstrap ALERT_EMAIL=you@example.com   # State bucket, CI roles, budget, repo variables, nightly environment
   ```

   Confirm subscription in AWS email.

4. GitHub -> Actions -> **Infrastructure** -> Run workflow (branch `main`):

   | Action | Then | Result |
   | --- | --- | --- |
   | `apply` | Review deployments -> Approve | ~35 min. Smoke test, then summary: site URL & ArgoCD access |
   | `destroy` | Review deployments -> Approve | Also nightly at 08:00 UTC |

## Commands

| Command | What |
| --- | --- |
| `make up` / `down` | Local stack start / stop & delete database |
| `make e2e` | Local stack + check web -> api -> database |
| `make check` | ALL checks CI runs |
| `make plan` | Plan ALL prod layers (needs AWS & `TF_STATE_BUCKET`) |
| `make security` | Blocking scans: secrets, IaC, Dockerfiles, workflows |
| `make sast` | App code report (Semgrep, npm audit) |
| `make bootstrap ALERT_EMAIL=` | One-time AWS setup (`bootstrap-check` - dry run) |
| `make smoke` | Live checks: site, ArgoCD, lockdown |
| `make kube-bench` | CIS EKS benchmark on live cluster - report in `kube-bench/` |
| `make bump VERSION=x.y.z` | Version everywhere (release branch) |
| `make help` | All targets |

## URLs

| What | URL |
| --- | --- |
| Web (local) | http://localhost:4000 |
| API (local) | http://localhost:3000/api/status |
| Web (AWS) | `https://<id>.cloudfront.net` - workflow summary |
| ArgoCD (AWS) | https://localhost:8080 - port-forward from workflow summary |

## Map

![Architecture](docs/diagrams/architecture.png)

```
apps/               api & web - kept as delivered
helm/charts/        App charts
k8s/argocd/         App of apps & AppProject
terraform/modules/  Tested modules
terraform/live/     Terragrunt: root.hcl + global + prod/<layer>
.github/workflows/  CI, release, infrastructure
.github/actions/    Shared tool installer, IaC setup
.github/            CONTRIBUTING, SECURITY, PR template, Renovate
.config/            Linter & scanner configs (dot-config)
ansible/            Bootstrap, smoke test, pre-destroy playbooks
scripts/            Version bump
docs/               Architecture, ADRs, diagrams
```

## Tools

| Tool | Role | Driven by |
| --- | --- | --- |
| Terraform | AWS: VPC, EKS, RDS, CloudFront, alarms | Terragrunt |
| Terragrunt | Layer order, outputs between layers, backend & provider ONCE | Infrastructure workflow |
| Ansible | AWS bootstrap, live smoke test | make, Infrastructure workflow |
| ArgoCD | Deploys charts from `main` | Terraform (platform layer) |
| Helm | App packaging | ArgoCD |
| Karpenter | Spot nodes for app pods, consolidation, interruption handling | Terraform (platform layer) |
| HPA | App replicas 2-6 on CPU | Helm charts |
| External Secrets | RDS password -> Kubernetes Secret | ArgoCD |
| GHCR | Images, provenance, SBOM | CI, Release workflow |
| cosign | Keyless image signature (Sigstore) | CI |
| Kyverno, ValidatingAdmissionPolicy | App pods ONLY our signed release images - block | Terraform (platform layer) |
| gitleaks, Trivy, Checkov, TFLint | Secrets & IaC - block | CI |
| Prowler | AWS account vs CIS 7.0 - report | Prowler workflow (weekly) |
| kubeconform, kube-linter | Kubernetes manifests - block | CI |
| actionlint, zizmor, shellcheck, ansible-lint | Workflows, scripts, playbooks - block | CI |
| hadolint | Dockerfiles - block | CI |
| CodeQL, Semgrep, SonarQube | SAST - report | CI, CodeQL workflow |
| npm audit, Dependency Review | SCA - report | CI, PR workflow |
| OWASP ZAP | DAST - report | CI (E2E), Infrastructure workflow (live site) |
| Falco | Runtime detection on every node -> CloudWatch alarm -> email | Terraform (platform layer) |
| kube-bench | CIS EKS benchmark - report | Ansible, Infrastructure workflow |
| Renovate | Dependency updates (NOT app npm) | Renovate app |
| Docker Compose | Local stack, E2E | make, CI |

## Workflow

![Delivery](docs/diagrams/delivery.png)

| Branch | From | Into |
| --- | --- | --- |
| `feature/*`, `fix/*` | `develop` | `develop` (squash) |
| `release/x.y.z` | `develop` | `main` (merge commit) |
| `hotfix/x.y.z` | `main` | `main` (merge commit) |

Merge into `main` -> tag, GitHub Release, images promoted, back-merge PR. Details: [CONTRIBUTING](.github/CONTRIBUTING.md) · [Architecture](docs/architecture.md) · [ADRs](docs/adr/) · [Security](.github/SECURITY.md)
