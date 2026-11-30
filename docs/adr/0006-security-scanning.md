# 0006. Security scanning & accepted risks

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

Report-only scanners are ignored: findings pile up, nobody reads job logs, a new real problem drowns in old accepted ones. A history scan with gitleaks found HashiCorp Vault unseal keys committed to `docs/README.md` in 2024 - the file-based Trivy secret scan never saw them because they were deleted from the current tree long ago.

## Decision

Every scanner **blocks** CI. The current state is a reviewed baseline, each accepted finding has a written reason:

| Scanner | Scope | Accepted findings |
| --- | --- | --- |
| gitleaks | Secrets in the whole git history | `.gitleaksignore` (fingerprints) |
| Trivy secret | Secrets in current files | - |
| Checkov | Terraform, Dockerfiles, GitHub Actions | `.checkov.yaml` (`skip-check` + reason) |
| Trivy config | Terraform, Helm charts, Dockerfiles | `.trivyignore.yaml` (`statement`) |

- Findings are uploaded as SARIF to GitHub code scanning (Security -> Code scanning)
- Cheap real fixes are made instead of accepting: default security group denies all, RDS logs to CloudWatch with retention, RDS tags on snapshots, CloudFront security response headers
- A new finding is either fixed or accepted in a PR that changes the ignore file - the reason is reviewed like code
- Accepted risks follow ADR-0005 (cost) & ADR-0002 (application kept as delivered)

### Vault unseal keys in history

- Vault was installed in an EKS cluster in 2024 and removed with the whole environment; its storage (EBS volume) was deleted - the keys can't unseal anything
- Rewriting history again would not help: commits of old pull requests stay reachable on GitHub forever
- Keys are treated as compromised & revoked; the fingerprints are in `.gitleaksignore` so CI blocks only **new** leaks

## Consequences

- CI is red on any new finding - security debt can't grow silently
- Ignore files show the complete list of accepted risks in one place
- Scanner updates can bring new rules and turn CI red without code changes - weekly `Security` workflow shows it early
