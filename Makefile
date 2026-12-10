# Same checks as CI, locally. Usage: make help
# Infrastructure NOT applied here - ONLY Infrastructure workflow (audit, approval, OIDC)

SHELL := /usr/bin/env bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

APPS              := api web
MODULES           := $(notdir $(wildcard terraform/modules/*))
CHARTS            := $(wildcard helm/charts/*/) k8s/argocd/apps/ $(dir $(wildcard k8s/addons/*/Chart.yaml))
KUBERNETES_VERSION ?= 1.36.0
CRD_SCHEMAS       := https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "} {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'

.PHONY: check
check: app-lint app-test tf-fmt tf-lint tf-test tf-live ansible-lint helm-lint security ## Run all checks (without integration & e2e)

# Applications

.PHONY: app-install
app-install: ## Install npm dependencies of applications
	@for app in $(APPS); do npm --prefix apps/$$app ci --no-audit --no-fund; done

.PHONY: app-lint
app-lint: ## ESLint & Prettier check
	@for app in $(APPS); do echo "== $$app"; npm --prefix apps/$$app run lint || true; npm --prefix apps/$$app run format:check || true; done

.PHONY: app-test
app-test: ## Unit tests with coverage
	@for app in $(APPS); do npm --prefix apps/$$app run test:coverage; done

.PHONY: app-test-integration
app-test-integration: ## API integration tests against PostgreSQL from docker compose
	docker compose up --detach --wait postgres
	DBHOST=localhost DBPORT=5432 DB=devopsdb DBUSER=app DBPASS=app npm --prefix apps/api run test:integration

.PHONY: up
up: ## Start local environment (http://localhost:4000)
	docker compose up --detach --build --wait

.PHONY: down
down: ## Stop local environment & delete database
	docker compose down --volumes

.PHONY: e2e
e2e: up ## End-to-end check: web -> api -> PostgreSQL
	curl -sS --fail http://localhost:4000/ | grep -oE "Welcome, it's [^<]+"

.PHONY: app-build
app-build: ## Build Docker images (devops-home-lab/<app>:local)
	@for app in $(APPS); do docker build -t devops-home-lab/$$app:local apps/$$app; done

# Terraform

.PHONY: tf-fmt
tf-fmt: ## Format Terraform & Terragrunt code
	terraform fmt -recursive terraform
	terragrunt hcl fmt --exclude-dir .terraform --working-dir terraform/live # NOT downloaded modules

.PHONY: tf-lint
tf-lint: ## TFLint
	tflint --init --config $(CURDIR)/.config/tflint.hcl
	tflint --recursive --config $(CURDIR)/.config/tflint.hcl --chdir terraform

.PHONY: tf-test
tf-test: ## Validate & test modules (mocked providers, no AWS access needed)
	@for module in $(MODULES); do \
		echo "== $$module"; \
		terraform -chdir=terraform/modules/$$module init -backend=false -input=false > /dev/null; \
		terraform -chdir=terraform/modules/$$module validate; \
		terraform -chdir=terraform/modules/$$module test; \
	done

.PHONY: tf-live
tf-live: ## Terragrunt config & live roots (NO AWS - mock outputs, no backend)
	TF_STATE_BUCKET=local-no-backend terragrunt hcl validate --working-dir terraform/live
	scripts/check-dependency-outputs.sh
	@for dir in $$(find terraform/live -name terragrunt.hcl -not -path '*/.terragrunt-cache/*' -printf '%h\n' | sort); do \
		echo "== $$dir"; \
		terraform -chdir=$$dir init -backend=false -input=false -lockfile=readonly > /dev/null; \
		terraform -chdir=$$dir validate; \
		[ ! -d $$dir/tests ] || terraform -chdir=$$dir test; \
	done

# Read-only, NO state lock. Empty env - next layers plan on mock outputs
.PHONY: plan
plan: ## Plan ALL prod layers (AWS credentials, TF_STATE_BUCKET)
	@[ -n "$${TF_STATE_BUCKET:-}" ] || { echo "Set TF_STATE_BUCKET (bucket from make bootstrap)"; exit 1; }
	terragrunt run --all --non-interactive --working-dir terraform/live/prod -- plan -lock=false

# Security

.PHONY: security
security: ## Blocking checks: secrets (gitleaks), IaC (Checkov, Trivy), Dockerfiles, workflows
	gitleaks git --redact --exit-code 1 .
	checkov --config-file .config/checkov.yaml
	trivy config --severity CRITICAL,HIGH,MEDIUM --ignorefile .config/trivyignore.yaml --skip-dirs .venv --skip-dirs '**/.terraform' --skip-dirs '**/.terragrunt-cache' --exit-code 1 . # Local downloads - NOT ours
	hadolint --config .config/hadolint.yaml apps/*/Dockerfile k8s/local/gitops-mirror/Dockerfile
	actionlint
	zizmor --min-severity medium .github/workflows
	shellcheck scripts/*.sh

.PHONY: sast
sast: ## Report-only: application code (Semgrep), dependencies (npm audit)
	semgrep scan --metrics=off --config p/javascript --config p/nodejsscan --config p/expressjs --config p/owasp-top-ten --exclude node_modules --exclude tests apps || true
	@for app in $(APPS); do echo "== $$app"; npm --prefix apps/$$app audit --omit=dev || true; done

# Helm

.PHONY: helm-lint
helm-lint: ## Helm lint, kubeconform validation, kube-linter
	@for chart in $(CHARTS); do \
		echo "== $$chart"; \
		values=""; [ -f $$chart/ci/test-values.yaml ] && values="-f $$chart/ci/test-values.yaml"; \
		helm lint --strict $$chart $$values; \
		helm template ci $$chart $$values | kubeconform -strict -summary \
			-kubernetes-version $(KUBERNETES_VERSION) \
			-schema-location default -schema-location '$(CRD_SCHEMAS)'; \
		[ "$$chart" = k8s/argocd/apps/ ] || helm template ci $$chart $$values | kube-linter lint --config .config/kube-linter.yaml -; \
	done

# Diagrams

.PHONY: diagrams
diagrams: ## Render docs/diagrams/*.py to PNG (needs uv & graphviz)
	@for d in docs/diagrams/*.py; do echo "== $$d"; uv run --quiet --no-project --with diagrams python $$d; done

# Ansible - AWS setup & live checks

export ANSIBLE_CONFIG := $(CURDIR)/ansible/ansible.cfg
VENV := .venv

# Rebuilt ONLY when pins change
$(VENV)/.installed: ansible/requirements.txt ansible/requirements.yml
	python3 -m venv $(VENV)
	$(VENV)/bin/pip install --quiet --disable-pip-version-check --require-hashes -r ansible/requirements.txt
	$(VENV)/bin/ansible-galaxy collection install -r ansible/requirements.yml
	touch $@

.PHONY: ansible-install
ansible-install: $(VENV)/.installed ## Python venv & collections for Ansible (pinned, hashed)

.PHONY: ansible-lint
ansible-lint: $(VENV)/.installed ## ansible-lint (production profile) & syntax check
	ansible-lint ansible/
	@for p in ansible/bootstrap.yml ansible/smoke.yml ansible/pre-destroy.yml ansible/kube-bench.yml ansible/local.yml ansible/chaos.yml ansible/backup.yml ansible/restore-test.yml; do $(VENV)/bin/ansible-playbook --syntax-check $$p; done

.PHONY: bootstrap
bootstrap: $(VENV)/.installed ## One-time AWS account setup: make bootstrap ALERT_EMAIL=you@example.com
	@ALERT_EMAIL="$(ALERT_EMAIL)" $(VENV)/bin/ansible-playbook ansible/bootstrap.yml

.PHONY: bootstrap-check
bootstrap-check: $(VENV)/.installed ## Bootstrap dry run: plan ONLY, changes nothing
	@ALERT_EMAIL="$(ALERT_EMAIL)" $(VENV)/bin/ansible-playbook ansible/bootstrap.yml --check

.PHONY: smoke
smoke: $(VENV)/.installed ## Live checks: site, ArgoCD, lockdown (AWS credentials, TF_STATE_BUCKET)
	@[ -n "$${TF_STATE_BUCKET:-}" ] || { echo "Set TF_STATE_BUCKET (bucket from make bootstrap)"; exit 1; }
	$(VENV)/bin/ansible-playbook ansible/smoke.yml

.PHONY: kube-bench
kube-bench: $(VENV)/.installed ## CIS EKS benchmark on live cluster - report in kube-bench/ (AWS credentials, TF_STATE_BUCKET)
	@[ -n "$${TF_STATE_BUCKET:-}" ] || { echo "Set TF_STATE_BUCKET (bucket from make bootstrap)"; exit 1; }
	$(VENV)/bin/ansible-playbook ansible/kube-bench.yml

# Local GitOps - k3d, NO AWS

.PHONY: chaos
chaos: $(VENV)/.installed ## Load + node loss drill: target=local (k3d) | target=aws. Report in chaos/
	$(VENV)/bin/ansible-playbook ansible/chaos.yml -e target=$(or $(target),local)

.PHONY: backup
backup: $(VENV)/.installed ## On-demand AWS Backup of RDS (AWS credentials, TF_STATE_BUCKET)
	$(VENV)/bin/ansible-playbook ansible/backup.yml

.PHONY: restore-test
restore-test: $(VENV)/.installed ## Backup -> restore to temp RDS -> query -> delete (~25 min, ~$0.02)
	$(VENV)/bin/ansible-playbook ansible/restore-test.yml

.PHONY: local-up
local-up: $(VENV)/.installed ## Local k3d: ArgoCD + ALL add-ons + apps from working tree (http://localhost:8080)
	$(VENV)/bin/ansible-playbook ansible/local.yml

.PHONY: local-sync
local-sync: $(VENV)/.installed ## Push working tree to local ArgoCD & wait Synced/Healthy
	$(VENV)/bin/ansible-playbook ansible/local.yml -e step=sync

.PHONY: local-down
local-down: $(VENV)/.installed ## Delete local k3d cluster & mirror
	$(VENV)/bin/ansible-playbook ansible/local.yml -e step=down

# Release

.PHONY: version
version: ## Show current version
	@cat VERSION

.PHONY: bump
bump: ## Bump version everywhere: make bump VERSION=1.2.0
	@[ -n "$(VERSION)" ] || { echo "Usage: make bump VERSION=x.y.z"; exit 1; }
	scripts/bump-version.sh $(VERSION)
