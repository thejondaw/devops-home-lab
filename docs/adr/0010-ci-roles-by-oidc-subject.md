# 0010. CI roles by OIDC subject

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

- ONE CI role with `AdministratorAccess`, trust `repo:<owner>@<id>/<repo>@<id>:*` - ANY workflow on ANY branch got admin. `plan` needed the same role as `apply`
- `plan` job ran in environment `prod` - waited for approval to READ
- Nightly destroy had NO environment - admin without any gate
- No audit of the AWS account itself - scanners checked OUR code, NOT the account (root MFA, CloudTrail, account-level S3 Block Public Access)

## Decision

GitHub OIDC `sub` claim decides the role. Jobs with `environment:` get `...:environment:<name>`, others `...:ref:refs/heads/<branch>` or `...:pull_request`.

| Role | Policies | Trusted subjects | Used by |
| --- | --- | --- | --- |
| `ci-apply` | `AdministratorAccess` | `environment:prod` (reviewers, `main` ONLY), `environment:nightly` (`develop` ONLY) - exact match | apply, destroy, nightly destroy |
| `ci-plan` | `ReadOnlyAccess` + EKS `AmazonEKSAdminViewPolicy` | `ref:refs/heads/*`, `pull_request` | plan (`-lock=false`, NO writes) |
| `ci-audit` | `SecurityAudit`, `ViewOnlyAccess` | `ref:refs/heads/develop` - exact match | Prowler weekly |

- Session 2 h for apply - 1 h default could expire mid-apply and leave state lock
- `terraform test` in `terraform/live/global`: apply trust exact & environment-only, ONLY apply is admin, audit ONLY from develop
- Prowler 5.54.0, CIS 7.0, `us-east-2` + global services, report ONLY (HTML artifact, FAIL count by severity in summary)
- `make bootstrap` sets `AWS_{APPLY,PLAN,AUDIT}_ROLE_ARN`, removes old `AWS_ROLE_ARN`, creates environment `nightly`

| Cost | Per run | Per month |
| --- | --- | --- |
| IAM roles, OIDC | $0 | $0 |
| Prowler (~5 min on GitHub runner, read-only API calls) | $0 | $0 |

## Consequences

- Apply role is STILL admin - creates IAM roles, VPC, EKS. Narrowing it (permissions boundary on created roles) is next step, NOT done
- Plan role reads Terraform state - state holds secrets (CloudFront origin header). Any branch can plan = any collaborator can read them. Accepted: solo repo, read-only role, branch push needs repo write
- `nightly` has NO reviewers by design - protected ONLY by branch policy (`develop`) & PR rules on `develop`
- Prowler findings are backlog - first scan: AWS-managed admin policy attached, NO CloudTrail trail, root WITHOUT hardware MFA, account-level S3 Block Public Access off, Security Hub off
- Supersedes CI role line of [ADR-0005](0005-cost-optimized-single-environment.md)
