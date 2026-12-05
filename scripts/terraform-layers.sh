#!/usr/bin/env bash
# Terraform layers in dependency order (CI): plan | apply | destroy <environment>
set -euo pipefail

action="${1:-}"
environment="${2:-}"
[[ "$action" =~ ^(plan|apply|destroy)$ && -n "$environment" ]] || { echo "Usage: $0 plan|apply|destroy <environment>" >&2; exit 1; }
: "${TF_STATE_BUCKET:?TF_STATE_BUCKET not set - make bootstrap}"

layers=(network eks database edge platform monitoring)
# Destroy reversed - platform removes ArgoCD apps BEFORE EKS is gone
[ "$action" = destroy ] && layers=(monitoring platform edge database eks network)

for layer in "${layers[@]}"; do
  dir="terraform/live/$environment/$layer"
  echo "::group::$action $layer"
  terraform -chdir="$dir" init -backend-config="bucket=$TF_STATE_BUCKET"
  case "$action" in
    # Next layers need outputs of previous - stop at FIRST layer with changes
    plan)
      terraform -chdir="$dir" plan -detailed-exitcode -lock=false && rc=0 || rc=$?
      [ "$rc" -eq 1 ] && exit 1
      [ "$rc" -eq 2 ] && { echo "::notice::$layer has changes - next layers NOT planned"; echo "::endgroup::"; break; } ;;
    apply)   terraform -chdir="$dir" apply -auto-approve ;;
    destroy) terraform -chdir="$dir" destroy -auto-approve ;;
  esac
  echo "::endgroup::"
done
