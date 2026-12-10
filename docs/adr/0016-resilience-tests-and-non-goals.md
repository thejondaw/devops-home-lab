# 0016. Resilience tests & deliberate non-goals

- **Status:** Accepted
- **Date:** 2026-12-10

## Context

- App nodes are spot (ADR-0009). Spot reclaim, node crash = normal, NOT rare. Claim "survives node loss" never measured
- Replicas could land on SAME node - one node took whole site
- Some prod practices skipped for cost. Must be written down, NOT forgotten

## Decision

**Spread & fast eviction** (api, web charts): replicas on DIFFERENT nodes (`DoNotSchedule`, cordoned / dead node NOT counted - `nodeTaintsPolicy: Honor`). Pods leave dead node after 30s, NOT default 300s.

**Chaos drill under load** (`ansible/chaos.yml`, `make chaos`, apply with `resilience=true`): k6 (`tests/load/site.js`) 2 req/s, every request = web -> api -> database. Rate = N-1: drain leaves ONE api pod (PDB minAvailable 1), one pod carries ~2.5 req/s (CPU-bound: 100m, new DB connection per request). At 5 req/s survivor overloaded -> readiness probe failed -> cascade, 68-76% good answers. Node chosen = one with web AND api pod.

| Phase | AWS | k3d | Must keep |
| --- | --- | --- | --- |
| graceful | `kubectl delete node` - Karpenter drains by PDB, terminates (spot interruption path) | `kubectl drain` | >= 98% good answers |
| hard | `aws ec2 terminate-instances`, NO warning | `docker kill` agent | >= 75% good answers (<= 45s outage-equivalent) |

Each phase waits apps back (>= 2 ready) before next. Report JSON in `chaos/`.

**Fail-closed webhooks need HA** - found by drill on k3d: Kyverno admission controller (1 replica) died with node -> signature webhook (`Fail`, ADR-0012) rejected EVERY new app pod -> web stuck 1/2 for 10+ min (ReplicaSet backoff). Fix:

| Webhook | Before | After |
| --- | --- | --- |
| Kyverno admission controller | 1 replica | 2 replicas, DIFFERENT nodes, PDB minAvailable 1 |
| Signature check (`signed-app-images`) | `Fail` | `Fail` - security choice stays, now HA |
| PSS restricted (`pod-security`, Audit) | `Fail` | `Ignore` - audit must NEVER block pods |

**Deliberate non-goals** - right for prod, NOT bought here:

| Not done | Prod would | Why NOT here | Price |
| --- | --- | --- | --- |
| Argo Rollouts canary | Shift 10% -> 50% -> 100% with metric analysis | Needs metric provider (Prometheus / CloudWatch analysis) & 2x pods during rollout. 2 replicas, no real traffic - canary signal = noise | +1 node ~$0.014/h + AMP/Prometheus |
| Multi-AZ RDS | YES, always - AZ outage = DB outage otherwise | Doubles DB price for env living < 1 day. Backups + restore drill (ADR-0015) cover data, NOT uptime | db.t4g.micro $0.016/h -> $0.032/h |
| Public API endpoint (original task) | Ingress for api behind auth / WAF | api serves ONLY web. Public = attack surface for nothing. NetworkPolicy allows ONLY web -> api | $0 - decision, NOT cost |

## Consequences

- Node loss PROVEN survivable with numbers, NOT assumed. Regression (e.g. replicas on one node) fails drill

| Run (2026-12-10) | graceful | hard |
| --- | --- | --- |
| k3d | 99.45% | 81.4% |
| AWS (Karpenter spot, ALB) | 98.6% | 99.45% - ALB check 5s x 2 drops dead target fast, Karpenter replaces node |
- Hard kill errors expected: dead pod stays in Service endpoints until node NotReady (~40s, EKS control plane setting - NOT ours). ALB check cut 45s -> 10s (interval 5s x 2). Bars: graceful from k3d measurement (99.45%), hard from physics - worst case all traffic to dead node 40 of 180s = 78% (k3d measured 81.4%)
- Load sized to app: 20 req/s saturated api (100m CPU) BEFORE any chaos - drill then measures capacity, NOT resilience. Real traffic above N-1 = raise HPA minimum, NOT drill bar
- Drill on AWS costs replacement node minutes (~$0.01) + ~10 min CI
- Non-goals visible to reviewer. Revisit when real traffic exists
