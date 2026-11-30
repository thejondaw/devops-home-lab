# 0002. Applications are kept as delivered

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

`apps/api` & `apps/web` imitate code handed over by a development team: outdated & vulnerable dependencies, lint errors, no tests. The goal of this repository is the platform (infrastructure, CI/CD, operations), not application code.

## Decision

- Application source code & npm dependencies are not changed (Renovate ignores npm)
- CI **detects and reports** every problem (ESLint, Prettier, Trivy, smoke test, SonarQube) but doesn't block - `strict: false` in `.github/workflows/ci.yaml`
- Packaging is owned by the platform: Dockerfiles are hardened (pinned digest, non-root, no package managers in runtime, `tini`)

## Consequences

- Pipelines stay green while showing real findings in job summaries
- In a real team `strict: true` makes the same checks blocking - a one-line change per application
