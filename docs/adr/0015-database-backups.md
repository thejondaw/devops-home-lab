# 0015. Database backups: AWS Backup & restore drill

- **Status:** Accepted
- **Date:** 2026-12-10

## Context

- Environment destroyed nightly (ADR-0005). RDS automated backups die WITH instance (`delete_automated_backups`), `skip_final_snapshot = true` - data has NO life beyond environment
- Backup never restored = NOT a backup

## Decision

**AWS Backup in `global` layer** (never destroyed): vault, daily plan 05:00 UTC (before nightly destroy), 7-day retention, selection by tag `Backup=daily`. RDS gets tag in database module - new environment joins plan with NO global change.

**On-demand backup before EVERY destroy** (`ansible/backup.yml`, destroy workflow, `make backup`): environment often lives < 1 day, scheduled job may never see it.

**Restore drill** (`ansible/restore-test.yml`, `make restore-test`, apply with `resilience=true`): fresh backup -> restore to NEW instance `<db>-restore-test` -> `psql` Job from cluster (same SG & subnets as real api) -> delete. `pre-destroy.yml` removes leftover drill instance.

| Alternative | Why NOT |
| --- | --- |
| `skip_final_snapshot = false` | Snapshot name must be unique per destroy, Terraform-owned, NO lifecycle - piles up forever |
| Plain RDS snapshot by script | Retention, schedule, restore = our code. AWS Backup does it, shows jobs |
| Cross-region / Vault Lock | Real prod: yes. Here: extra cost, NO compliance need |

| Cost (us-east-2, AWS Pricing API) | Per hour | Per month |
| --- | --- | --- |
| Vault, plan, selection | $0 | $0 |
| Snapshot storage $0.095 / GB-month, incremental, small DB (~1-2 GB billed) | < $0.001 | ~$0.10-0.20 |
| Worst case: 7 full 20 GB points | ~$0.02 | ~$13 |
| Restore drill: db.t4g.micro $0.016/h, ~15 min | $0.016 while running | ~$0.004 per drill |

## Consequences

- Data survives destroy for 7 days. Restore path PROVEN by drill, NOT assumed - first live run 2026-12-10: backup ~4 min, restore ~20 min
- Raw restore metadata from AWS Backup does NOT restore: DBSnapshotIdentifier & DBName rejected, IOPS invalid for gp3 < 400 GB, Port "0". Drill passes ALLOWLIST of restore params, port from source endpoint
- Destroy ~5 min longer (snapshot of small DB)
- Restored instance keeps source master password - drill reads it from source's AWS-managed secret, NEVER logs it
- Retention change = `backup_retention_days` in `global`
- Snapshot storage billed after destroy (NO free allocation without instance) - check in Cost Explorer `RDS:ChargedBackupUsage`
