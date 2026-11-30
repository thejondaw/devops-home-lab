# 0004. GitOps deploy & image promotion

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

Deploy must be reproducible & auditable: what runs in the cluster must be visible in Git. The image deployed to production must be exactly the image that was tested, not a rebuild (rebuild can pull different base image layers or dependencies).

## Decision

- **ArgoCD** (app-of-apps, installed by Terraform) syncs `helm/charts/*` from `main` into the cluster. CI never talks to the cluster
- **Build once, promote:** release branch builds `<version>-rc.<sha>`, release workflow re-tags the same manifest as `<version>` in GHCR (no rebuild)
- Production image tag is set in `helm/charts/*/values.yaml` by `scripts/bump-version.sh` on the release branch - it goes through PR review together with the code
- Registry is GHCR (public, free): nothing to pay or keep between environment runs, no pull secret in the cluster

## Consequences

- Rollback = revert in Git (or ArgoCD rollback to previous sync)
- No CI credentials for the cluster; no bot commits into protected branches
- Short window after merge when ArgoCD may try to pull `<version>` before promotion finishes - kubelet retries, pods start once the tag exists
- `develop` images (`dev-<sha>`) are built & published, but there is no `dev` environment yet (see ADR-0005)
