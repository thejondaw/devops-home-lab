#!/usr/bin/env bash
# Every dependency.<name>.outputs.<key> in terragrunt.hcl must be a REAL output of that layer
# mock_outputs hide missing ones on plan - apply fails halfway. Usage: scripts/check-dependency-outputs.sh [terraform/live]
set -euo pipefail

live="${1:-terraform/live}"
fail=0

while IFS= read -r unit; do
  dir=$(dirname "$unit")
  # dependency "name" { config_path = "../x" } -> name=../x
  deps=$(awk '/^dependency "/ { gsub(/"/, "", $2); name = $2 } name && /config_path/ { gsub(/[" ]/, "", $0); split($0, kv, "="); print name "=" kv[2]; name = "" }' "$unit")
  while IFS= read -r ref; do
    name=$(cut -d. -f2 <<< "$ref")
    key=$(cut -d. -f4 <<< "$ref")
    target=$(grep "^$name=" <<< "$deps" | cut -d= -f2)
    [ -n "$target" ] || { echo "$unit: dependency \"$name\" NOT declared"; fail=1; continue; }
    grep -qE "^output \"$key\"" "$dir/$target"/*.tf 2>/dev/null || { echo "$unit: $ref - NO output \"$key\" in $(realpath --relative-to=. "$dir/$target")"; fail=1; }
  done < <(grep -oE 'dependency\.[a-z_]+\.outputs\.[a-z_]+' "$unit" | sort -u)
done < <(find "$live" -name terragrunt.hcl -not -path '*/.terragrunt-cache/*' | sort)

[ "$fail" -eq 0 ] && echo "Dependency outputs OK"
exit "$fail"
