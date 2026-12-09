# 0013. Runtime security: Falco, kube-bench, live ZAP

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

- Scanners check code & images BEFORE deploy. Nothing watches what runs: shell in container, read of `/etc/shadow`, unexpected binary
- Cluster config vs CIS EKS benchmark never checked
- ZAP scanned ONLY local docker compose - NOT real path with CloudFront, ALB, security headers

## Decision

**Falco** (chart 9.2.2, Falco 0.45.2) DaemonSet on every node, modern eBPF driver - NO kernel module, works on AL2023 & Bottlerocket.

Alert path - NO new services:

```
Falco JSON (stdout) -> Container Insights (already ships logs) -> metric filter -> FalcoAlerts metric -> alarm -> SNS -> email
```

| Alternative | Why NOT |
| --- | --- |
| falcosidekick -> CloudWatch | Extra Deployment, IAM role, Pod Identity - for SAME result |
| GuardDuty EKS Runtime Monitoring | Paid per vCPU, NOT open-source, less to learn |

- Priority `notice`+ (default `debug` = noise & log cost). Rules fixed at install (falcoctl follow off)
- `Contact K8S API Server From Container` ignored in system namespaces (ArgoCD, Kyverno, ESO, agents call API by design - ~55 alerts/hour, alarm NEVER clears). `app` stays watched - pods there have NO token
- Filter pattern checked with `aws logs test-metric-filter`: alert lines match (raw & merged JSON), Falco info lines & app logs do NOT

**kube-bench** v0.16.0 (digest pinned), benchmark `eks-1.8.0`, Job on managed AL2023 node after apply. Bottlerocket has NO kubelet files kube-bench reads - managed node ONLY. Report: step summary + artifact

**ZAP baseline** on live CloudFront URL after apply - passive, same image as CI E2E. Report ONLY - findings belong to apps (ADR-0002)

| Cost | Per hour | Per month (24/7) |
| --- | --- | --- |
| Falco pods (50m CPU, 256Mi per node - fits current nodes) | $0 | $0 |
| Falco logs to CloudWatch (notice+, quiet cluster - well under 1 GB) | < $0.001 | < $0.50 |
| Metric filter | $0 | $0 |
| Alarm `runtime-falco-alert` | ~$0.0001 | $0.10 |
| kube-bench, ZAP (GitHub runner, minutes) | $0 | $0 |

## Consequences

- Falco alert -> email within ~5 min. Details: Logs Insights on `/aws/containerinsights/<cluster>/application`, filter `kubernetes.container_name = 'falco'`
- Other false positives from system pods: tune with custom rules (`customRules`), NOT by raising priority
- kube-bench & ZAP NEVER fail apply - smoke test does. Findings = backlog
- kube-bench Job needs `hostPID` - runs in `kube-system` (NOT under PSS restricted), removed after run (TTL as backup)
