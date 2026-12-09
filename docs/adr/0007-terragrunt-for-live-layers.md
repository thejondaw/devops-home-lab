# 0007. Terragrunt for live layers

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

`terraform/live` has 7 root modules (global + 6 prod layers), each with its own state. Before Terragrunt:

- `backend.tf` & AWS `providers.tf` copied into every layer - only key & `Component` tag differ
- 5 layers read other layers via `terraform_remote_state` - 14 data sources, bucket & keys repeated
- Layer order hardcoded in `scripts/terraform-layers.sh`, reversed for destroy
- `plan` stopped at the FIRST layer with changes - on an empty environment only `network` was planned

## Decision

Terragrunt 1.2.4 drives `terraform/live`. Modules (`terraform/modules`) stay plain Terraform with `terraform test`.

| What | How |
| --- | --- |
| Backend | `root.hcl` `remote_state` -> `backend_generated.tf`. Bucket from `TF_STATE_BUCKET`, keys UNCHANGED - NO state migration |
| AWS provider | `root.hcl` `generate` - tags from unit path (`Environment`, `Component`) |
| Outputs between layers | `dependency` blocks -> typed variables. NO `terraform_remote_state` |
| Order | `run --all` builds graph from dependencies: `database` & `edge` in parallel, destroy reversed |
| Empty environment | `mock_outputs` for `init`, `validate`, `plan`, `destroy` - NEVER `apply` |
| Relative module paths | `source = ".../terraform//live/<unit>"` - whole `terraform/` copied to `.terragrunt-cache` |
| `global` | Outside `prod` - `run --all` there does NOT touch it. ONLY `make bootstrap` applies it |
| CI | Same binary pinned in workflows, checksum verified. `hcl fmt`, `hcl validate`, `dag graph` - no AWS |

| Cost | Before | After |
| --- | --- | --- |
| Tool | $0 | $0 (open source, MPL-2.0) |
| AWS resources | - | Same - verified: `global` plan identical to plain Terraform |

## Consequences

- One more tool to install (`terragrunt`), README & `make bootstrap` check it
- `plan` on an empty environment shows ALL layers (mocked IDs) - more useful review, but IDs like `vpc-mock` are fake
- Mock CA in `platform` is a self-signed public cert (`CN=mock`) - kubectl provider parses PEM even on `plan`
- Plain `terraform -chdir=terraform/live/...` no longer works for live layers (no backend) - use `terragrunt` or `make plan`
- Adding `dev` = copy `terraform/live/prod` folder - backend keys & tags follow the path automatically
