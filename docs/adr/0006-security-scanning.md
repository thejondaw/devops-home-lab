# 0006. Security scanning & accepted risks

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

Report-only scanners are ignored: findings pile up, nobody reads job logs, a new real problem drowns in old accepted ones. A history scan with gitleaks found HashiCorp Vault unseal keys committed to `docs/README.md` in 2024 - the file-based Trivy secret scan never saw them because they were deleted from the current tree long ago.

## Decision

DevSecOps pipeline with two rules:

1. **Platform code** (Terraform, Helm, Dockerfiles, workflows, secrets) is ours - every scanner **blocks**. The current state is a reviewed baseline, each accepted finding has a written reason
2. **Application code** (`apps/`) is kept as delivered (ADR-0002) - every scanner **reports** (job summary, Security -> Code scanning, artifacts) but doesn't block. `strict: true` turns the app gates on

| Stage | Tool | Scope | Accepted findings | Blocks |
| --- | --- | --- | --- | :---: |
| Secrets | gitleaks | whole git history | `.gitleaksignore` | ✅ |
| Secrets | Trivy, GitHub push protection | current files, every push | - | ✅ |
| IaC | Checkov | Terraform, Helm, Dockerfiles, GitHub Actions | `.config/checkov.yaml` | ✅ |
| IaC | Trivy config (tfsec successor) | Terraform, Helm, Dockerfiles | `.config/trivyignore.yaml` | ✅ |
| IaC | TFLint, `terraform test` | Terraform | - | ✅ |
| Kubernetes | kubeconform, kube-linter | rendered Helm charts | `.config/kube-linter.yaml` | ✅ |
| Dockerfile | hadolint | Dockerfiles | `.config/hadolint.yaml` | ✅ |
| Pipeline | actionlint, zizmor | GitHub Actions | - | ✅ |
| Posture | OpenSSF Scorecard | repository settings & practices | - | report |
| SAST | CodeQL, Semgrep, SonarQube | application code | - | report |
| SCA | npm audit, Dependency Review | application dependencies | - | report |
| Container | Trivy image | built images | - | report |
| DAST | OWASP ZAP baseline | running stack (docker compose), live site after apply ([ADR-0013](0013-runtime-security.md)) | - | report |
| Supply chain | SBOM (CycloneDX) & build provenance attestations | published images | - | - |

- tfsec is not used separately: it was merged into Trivy (`trivy config`), which is already in the pipeline
- Findings are uploaded as SARIF to GitHub code scanning (Security -> Code scanning)
- Cheap real fixes are made instead of accepting: default security group denies all, RDS logs with retention, CloudFront security headers, PDB evicts unhealthy pods, high UID (10001) for containers, minimal workflow permissions
- A new platform finding is either fixed or accepted in a PR that changes an ignore file - the reason is reviewed like code
- Accepted risks follow ADR-0005 (cost) & ADR-0002 (application kept as delivered)

### Vault unseal keys in history

- Vault was installed in an EKS cluster in 2024 and removed with the whole environment; its storage (EBS volume) was deleted - the keys can't unseal anything
- Rewriting history again would not help: commits of old pull requests stay reachable on GitHub forever
- Keys are treated as compromised & revoked; the fingerprints are in `.gitleaksignore` so CI blocks only **new** leaks

## Consequences

- CI is red on any new finding - security debt can't grow silently
- Ignore files show the complete list of accepted risks in one place
- Scanner updates can bring new rules and turn CI red without code changes - weekly `Security` workflow shows it early
