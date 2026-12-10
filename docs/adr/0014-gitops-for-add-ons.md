# 0014. GitOps for add-ons, Grafana, Policy Reporter, local k3d

- **Status:** Accepted
- **Date:** 2026-12-10

## Context

- Terraform installed 10+ add-ons (`helm_release`, `kubectl_manifest`). ArgoCD showed ONLY api & web: Falco, Kyverno, Karpenter were invisible, drift NOT detected
- Add-on version bump = Terraform apply of whole platform layer (~10 min, all-or-nothing)
- Metrics & alarms live in CloudWatch, but nobody can SEE them in one place. Kyverno reports exist ONLY as CRDs
- Every change was tested on AWS ONLY (~$0.20/hour + 20 min apply). No local loop

## Decision

**GitOps Bridge, app-of-apps.** Terraform keeps ONLY what needs AWS: ArgoCD itself, IAM / Pod Identity, root Application. It passes environment data (cluster name, VPC, subnets, roles) into root app `valuesObject`. Everything else = ArgoCD Application per add-on.

| Piece | Where |
| --- | --- |
| Add-on list, versions, waves | `k8s/argocd/apps/values.yaml` (`addons:`) |
| Static values | `k8s/addons/<name>/values.yaml` (multi-source `$values`) |
| Our own manifests (NodePool, policies, SecretStore, dashboards) | local charts `k8s/addons/<name>/` |
| ArgoCD values | `k8s/argocd/values.yaml` - SAME file for Terraform & k3d |
| Environment data | Terraform `locals.addons` -> root app |

- Order by sync waves: LBC (-4) -> CRD owners (-3) -> things using CRDs (-2) -> api (0) -> web (1). Child Application health restored (argocd-cm Lua) - waves wait for REAL health
- Own AppProject `platform`: ONLY add-on repos & namespaces. Apps project unchanged
- Destroy: `ansible/tasks/delete-apps.yml` deletes apps by wave, reverse - Karpenter nodes gone BEFORE Terraform removes Karpenter

| Alternative | Why NOT |
| --- | --- |
| ApplicationSet + cluster secret labels | ONE cluster - generator adds indirection, nothing to generate |
| Keep `helm_release` | Invisible in ArgoCD, drift NOT healed, slow bump |
| EKS add-ons (AWS-managed) | Covers ~4 of 10, NOT GitOps, AWS-only |

**Grafana** (grafana-community chart 14.9.0) reads CloudWatch through Pod Identity, read-only policy from Grafana docs. NO Prometheus: Container Insights already collects. Dashboards = JSON in Git (`grafana-dashboards` chart), read-only in UI.

**Policy Reporter** 3.11.2 + UI + Kyverno plugin: reports from Kyverno & `pod-security` (restricted, Audit) in browser.

**Local k3d** (`make local-up`): same ArgoCD values, same add-ons, AWS-only ones off (LBC, Karpenter, SecretStore, Falco - NO eBPF in rootless Docker). Working tree pushed to git-daemon in k3d network - ArgoCD syncs uncommitted changes, NO GitHub push.

| Cost | Per hour | Per month (24/7) |
| --- | --- | --- |
| Grafana pod (50m CPU, 128Mi - fits current nodes) | $0 | $0 |
| Policy Reporter + UI + plugin (~100m CPU, ~200Mi) | $0 | $0 |
| CloudWatch GetMetricData ($0.01 / 1000 metrics; 17 panels, refresh 5m, ONLY while open) | ~$0.002 | ~$1.50 if open 24/7 |
| Logs Insights in dashboard ($0.005 / GB scanned, small log group) | < $0.001 | < $0.50 |
| ArgoCD controller 768Mi -> 1Gi limit (same node) | $0 | $0 |
| Local k3d | $0 | $0 |

## Consequences

- ArgoCD = full picture: 15 Applications, drift on ANY add-on healed or shown
- Add-on bump = PR changing ONE version line, Renovate sees it
- Terraform state smaller, platform apply faster. Terraform test checks env data reaches root app
- First sync slower: CRDs (Kyverno, ESO, Karpenter) via Server-Side Apply, waves serial
- ArgoCD now critical path for add-ons: if ArgoCD broken, NO add-on change rolls out. Mitigation: ArgoCD itself stays in Terraform
- Grafana admin password = chart-generated Secret. NO public endpoint - port-forward ONLY
