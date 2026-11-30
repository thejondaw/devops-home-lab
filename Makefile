# Local shortcuts - the same checks CI runs (.github/workflows/_*.yaml), before you push
#
#   make help
#
# Infrastructure is NOT applied from here - only by "Infrastructure" workflow (audit log, approvals, OIDC)

SHELL := /usr/bin/env bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

APPS              := api web
MODULES           := $(notdir $(wildcard terraform/modules/*))
CHARTS            := $(wildcard helm/charts/*/) k8s/argocd/apps/
KUBERNETES_VERSION ?= 1.36.0
CRD_SCHEMAS       := https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "} {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

.PHONY: check
check: app-lint app-test tf-fmt tf-lint tf-test helm-lint ## Run all checks

# ==================== APPLICATIONS ==================== #

.PHONY: app-install
app-install: ## Install npm dependencies of applications
	@for app in $(APPS); do npm --prefix apps/$$app ci --no-audit --no-fund; done

.PHONY: app-lint
app-lint: ## ESLint & Prettier check
	@for app in $(APPS); do echo "== $$app"; npm --prefix apps/$$app run lint || true; npm --prefix apps/$$app run format:check || true; done

.PHONY: app-test
app-test: ## Jest
	@for app in $(APPS); do npm --prefix apps/$$app test -- --passWithNoTests; done

.PHONY: app-build
app-build: ## Build Docker images (devops-lab/<app>:local)
	@for app in $(APPS); do docker build -t devops-lab/$$app:local apps/$$app; done

# ===================== TERRAFORM ====================== #

.PHONY: tf-fmt
tf-fmt: ## Format Terraform code
	terraform fmt -recursive terraform

.PHONY: tf-lint
tf-lint: ## TFLint
	tflint --init --config $(CURDIR)/.tflint.hcl
	tflint --recursive --config $(CURDIR)/.tflint.hcl --chdir terraform

.PHONY: tf-test
tf-test: ## Validate & test modules (mocked providers, no AWS access needed)
	@for module in $(MODULES); do \
		echo "== $$module"; \
		terraform -chdir=terraform/modules/$$module init -backend=false -input=false > /dev/null; \
		terraform -chdir=terraform/modules/$$module validate; \
		terraform -chdir=terraform/modules/$$module test; \
	done

# ======================== HELM ======================== #

.PHONY: helm-lint
helm-lint: ## Helm lint & kubeconform validation
	@for chart in $(CHARTS); do \
		echo "== $$chart"; \
		values=""; [ -f $$chart/ci/test-values.yaml ] && values="-f $$chart/ci/test-values.yaml"; \
		helm lint --strict $$chart $$values; \
		helm template ci $$chart $$values | kubeconform -strict -summary \
			-kubernetes-version $(KUBERNETES_VERSION) \
			-schema-location default -schema-location '$(CRD_SCHEMAS)'; \
	done

# ====================== RELEASE ======================= #

.PHONY: version
version: ## Show current version
	@cat VERSION

.PHONY: bump
bump: ## Bump version everywhere: make bump VERSION=1.2.0
	@[ -n "$(VERSION)" ] || { echo "Usage: make bump VERSION=x.y.z"; exit 1; }
	scripts/bump-version.sh $(VERSION)
