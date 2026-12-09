# 0012. Signed images admission: cosign & Kyverno

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

- CI publishes provenance & SBOM attestations, but cluster NEVER checks them - any image that reaches a Deployment runs
- Stolen GHCR token, typo in chart, `kubectl run` by hand = unreviewed code in prod
- ArgoCD AppProject limits repo & kinds, NOT images

## Decision

**Sign:** CI signs every published image by digest - `cosign sign` keyless (GitHub OIDC -> Fulcio cert, Rekor log). NO keys to store or rotate. Classic `.sig` format - Kyverno verifies it for years.

**Admit** (pods in `app` namespace, CREATE & UPDATE, fail closed):

| Check | Engine | Why this engine |
| --- | --- | --- |
| Image from `ghcr.io/<owner>/devops-home-lab/` - incl. init & debug containers | ValidatingAdmissionPolicy (Kubernetes native) | Kyverno image policy sees ONLY images matching its glob - foreign image would pass |
| Signature: issuer GitHub Actions, subject `_app.yaml@refs/heads/(release\|hotfix)/*` | Kyverno `ImageValidatingPolicy` (new API, `ClusterPolicy` deprecated in 1.20) | Signature verification needs registry & Rekor - NOT possible in CEL |

- ONLY release/hotfix builds pass - reviewed rc images. `dev-*` from develop are signed but rejected in prod
- Promotion (`rc` -> `x.y.z`) is extra tag on SAME digest - signature stays valid
- Kyverno 1.20 (chart 3.10.0), admission controller ONLY: background, cleanup, reports controllers off
- Tags NOT rewritten to digests (`mutateDigest: false`) - ArgoCD would see drift
- Smoke test: server-side dry run of foreign & unsigned pod - both MUST be rejected

Checked before merge with kyverno CLI 1.20 on policies rendered by Terraform & real keyless-signed image: right signer pass, wrong signer / unsigned / foreign registry fail.

| Cost | Per hour | Per month |
| --- | --- | --- |
| cosign, Fulcio, Rekor (public Sigstore) | $0 | $0 |
| Kyverno admission controller (100m CPU, 128Mi on system nodes - fits) | $0 | $0 |

## Consequences

- Image released BEFORE this change (unsigned) can NOT start new pods - next release must ship signed images. Env is ephemeral - apply after release
- Kyverno down = NO new app pods (scale, spot replacement) - fail closed on purpose. System namespaces NOT affected
- Depends on public Sigstore (Fulcio, Rekor) & GHCR availability at admission
- Verify by hand (cosign v3 needs `--new-bundle-format=false` for classic `.sig`): `cosign verify <image> --new-bundle-format=false --certificate-identity-regexp '^https://github\.com/<owner>/devops-home-lab/\.github/workflows/_app\.yaml@refs/heads/(release|hotfix)/' --certificate-oidc-issuer https://token.actions.githubusercontent.com`
