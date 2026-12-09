# 0008. Ansible for bootstrap & smoke tests

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

- `scripts/bootstrap.sh` (69 lines Bash): state bucket, global layer, repo variables. Re-run ALWAYS rewrote repo variables, NO dry run
- After `apply` nothing checked the live environment: green workflow != working site. Lockdown (ALB ONLY via CloudFront, private RDS, Pod Security) was trusted, NOT tested
- No servers to configure - EKS nodes come from AMIs. Ansible here = API orchestration from one control node (`localhost`)

## Decision

| Playbook | What | Runs |
| --- | --- | --- |
| `ansible/bootstrap.yml` | Bucket (`amazon.aws.s3_bucket`), global plan -> confirm -> apply, repo variables ONLY when different | `make bootstrap`, `make bootstrap-check` (`--check` - plan ONLY, lock skipped) |
| `ansible/smoke.yml` | Site shows DB time, security headers, HTTP -> HTTPS, ArgoCD apps Synced & Healthy, namespace `restricted`, ALB NOT reachable directly, RDS private & encrypted, NetworkPolicy, Bottlerocket, admission, Falco | CI after `apply`, `make smoke` |
| `ansible/kube-bench.yml` | CIS EKS benchmark job on managed node - report ONLY | CI after `apply`, `make kube-bench` |

- Pinned: `requirements.txt` with hashes (`--require-hashes`, from `requirements.in`), collections in `requirements.yml`, ansible-lint in workflow
- Python 3.13 - ansible-core 2.22 needs it, `actions/setup-python` in CI
- Alert email: env var ONLY, `no_log`, Terraform `sensitive` - NOT in logs or plan
- ansible-lint `production` profile + syntax check in CI (path filter `ansible/`)

| Cost | Before | After |
| --- | --- | --- |
| Tools | $0 | $0 (GPL-3.0, open source) |
| Smoke test | - | ~1-3 min of the apply job, read-only API calls - $0 |

## Consequences

- Bootstrap needs `make` venv (Python 3.13) instead of plain Bash
- `amazon.aws.s3_bucket` has NO check mode - `bootstrap-check` skips bucket step
- Smoke fails the apply job but does NOT destroy - environment stays for debugging, nightly destroy cleans up
- `pre-destroy` playbook comes with Karpenter (ADR next) - nodes outside Terraform
