#!/usr/bin/env bash
# Bump version everywhere: VERSION, package.json/lock, Chart.yaml, values.yaml image tag
# Usage: make bump VERSION=1.2.0 (on release/* or hotfix/*)
set -euo pipefail

version="${1:-}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: $0 x.y.z (current $(cat VERSION))" >&2
  exit 1
fi

cd "$(git rev-parse --show-toplevel)"
current=$(cat VERSION)

# MUST be greater - sort -V puts greater last
if [ "$version" = "$current" ] || [ "$(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -1)" != "$version" ]; then
  echo "$version NOT greater than $current" >&2
  exit 1
fi

echo "$version" > VERSION

for app in apps/*/; do
  # Root package ONLY - line after "name" (top level & packages[""])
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
