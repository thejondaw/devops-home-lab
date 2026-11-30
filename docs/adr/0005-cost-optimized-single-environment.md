# 0005. Cost-optimized single environment

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

This is a self-learning lab paid from a personal budget. A "real" setup with three environments (dev, stage, prod), Multi-AZ database and NAT gateways costs several hundred USD per month.

## Decision

- One environment - `prod`. Layout supports more: `terraform/live/<env>/`, environment validation in variables, GitHub Environments
- Cheapest option that still does the job:

| Component | Choice | Production alternative |
| --- | --- | --- |
| Nodes | 2 x t3.medium SPOT | On-Demand or mixed node groups |
| NAT | fck-nat t4g.nano instance (~$3 vs ~$33) | NAT Gateway per AZ |
| Database | RDS db.t4g.micro, single-AZ | Multi-AZ |
| HTTPS | CloudFront default certificate (no domain) | Route53 domain + ACM on ALB |
| Security | No WAF | AWS WAF managed rules |
| Registry | GHCR (public, free) | ECR with immutable tags & VPC endpoints |
| CI role | `AdministratorAccess` | Least-privilege roles for plan / apply |
| EKS API | Public endpoint | Private endpoint + self-hosted runners |

- **Ephemeral:** environment is created on demand and destroyed nightly (`Infrastructure` workflow) - only the `global` layer (OIDC role, alerts, budget - $0) and the state bucket persist

## Consequences

- ~$150/month if left running, a few dollars per demo day
- No place to test a release before production: release candidates are verified by CI only
- Adding `dev`/`stage` = copy `terraform/live/prod`, change `environment` & state keys, add ArgoCD app-of-apps tracking `develop`
