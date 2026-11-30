#!/usr/bin/env bash
# Bump version of the product in all places at once (run on release/* or hotfix/* branch)
#
#   scripts/bump-version.sh 1.2.0
#
# - VERSION                       - single source of truth, release workflow reads it
# - apps/*/package.json           - application version
# - helm/charts/*/Chart.yaml      - chart version & appVersion
# - helm/charts/*/values.yaml     - image tag deployed by ArgoCD after merge into main
set -euo pipefail

version="${1:-}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: $0 <major.minor.patch>   (current: $(cat VERSION))" >&2
  exit 1
fi

cd "$(git rev-parse --show-toplevel)"
current=$(cat VERSION)

# New version must be greater than current (sort -V puts the greater one last)
if [ "$version" = "$current" ] || [ "$(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -1)" != "$version" ]; then
  echo "Version $version must be greater than current $current" >&2
  exit 1
fi

echo "$version" > VERSION

for app in apps/*/; do
  # Root package version: package.json & package-lock.json (top level & packages[""]) - line after "name"
  for file in "$app/package.json" "$app/package-lock.json"; do
    sed -i -E "/^ +\"name\": \"devops-lab-[a-z]+\",$/{n;s/\"version\": \"[^\"]+\"/\"version\": \"$version\"/}" "$file"
  done
done

for chart in helm/charts/*/; do
  sed -i -E "s/^version: .*/version: $version/; s/^appVersion: .*/appVersion: \"$version\"/" "$chart/Chart.yaml"
  sed -i -E "s/^(  tag: )\"[^\"]*\"/\1\"$version\"/" "$chart/values.yaml"
done

echo "Version: $current -> $version"
git --no-pager diff --stat
