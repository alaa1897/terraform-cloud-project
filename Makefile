# Daily workflow on AWS Learner Lab
#   make creds                -> lab credentials from the clipboard (start of each session)
#   make secrets              -> same credentials to GitHub Actions
#   make up      ENV=dev      -> create the whole platform and wait until the app answers
#   make test-all ENV=dev     -> run the required tests, evidence in docs/evidence/
#   make down    ENV=dev      -> destroy everything + verify nothing billable remains (END of every session)
#
# The bootstrap layer (state bucket + ECR) is created once with `make bootstrap` and never destroyed.

ENV        ?= dev
ENV_DIR    := environments/$(ENV)
TF         := terraform
STATE_BUCKET = $(shell $(TF) -chdir=bootstrap output -raw state_bucket_name 2>/dev/null)
export ENV

.PHONY: help creds secrets bootstrap fmt lint validate init plan up down check-billable outputs \
        k3s argocd-password grafana-password test-web test-distribution test-failover test-scaling \
        test-db-security test-all app-test

help:
	@grep -E '^[a-z0-9-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-18s %s\n", $$1, $$2}'

# --- session -------------------------------------------------------------------
creds: ## Start of each lab session: write lab credentials from the clipboard
	bash ./scripts/set-lab-creds.sh

secrets: ## Push the current Learner Lab credentials to GitHub Actions secrets
	bash ./scripts/refresh-gh-secrets.sh

# --- terraform -----------------------------------------------------------------
bootstrap: ## One-time: create the S3 state bucket and ECR repository
	$(TF) -chdir=bootstrap init -input=false
	$(TF) -chdir=bootstrap apply -input=false

fmt: ## Format all Terraform code
	$(TF) fmt -recursive

lint: ## fmt check + tflint on the whole repo
	$(TF) fmt -check -recursive
	tflint --init && tflint --recursive --config "$(CURDIR)/.tflint.hcl"

validate: ## Validate bootstrap and every environment (no backend needed)
	@for d in bootstrap environments/*; do \
		echo "==> $$d"; \
		$(TF) -chdir=$$d init -backend=false -input=false >/dev/null && $(TF) -chdir=$$d validate || exit 1; \
	done

init: ## Init the selected environment against the S3 backend
	@test -n "$(STATE_BUCKET)" || (echo "State bucket unknown: run 'make bootstrap' first" && exit 1)
	$(TF) -chdir=$(ENV_DIR) init -input=false -reconfigure -backend-config="bucket=$(STATE_BUCKET)"

plan: init ## Plan the selected environment
	$(TF) -chdir=$(ENV_DIR) plan -input=false -out=tfplan
	$(TF) -chdir=$(ENV_DIR) show -no-color tfplan > $(ENV_DIR)/plan.txt

up: init ## Create the whole platform for ENV (timed) and wait for the application
	@start=$$(date +%s); \
	$(TF) -chdir=$(ENV_DIR) apply -input=false -auto-approve && \
	echo "Infrastructure up in $$(( $$(date +%s) - start ))s" && \
	bash ./scripts/wait-for-app.sh

down: init ## Destroy the whole platform for ENV, then verify nothing billable is left
	@start=$$(date +%s); \
	$(TF) -chdir=$(ENV_DIR) destroy -input=false -auto-approve && \
	echo "Platform destroyed in $$(( $$(date +%s) - start ))s"
	bash ./scripts/check-billable.sh | tee docs/evidence/destroy-$(ENV).txt

check-billable: ## List any billable resources still running in the region
	bash ./scripts/check-billable.sh

outputs: ## Show the outputs (URLs, IDs) of ENV
	$(TF) -chdir=$(ENV_DIR) output

# --- cluster -------------------------------------------------------------------
k3s: ## Run a command on the k3s server via SSM: make k3s CMD="kubectl get pods -A"
	bash ./scripts/k3s-exec.sh "$(CMD)"

argocd-password: ## ArgoCD admin password
	bash ./scripts/passwords.sh argocd

grafana-password: ## Grafana admin password
	bash ./scripts/passwords.sh grafana

# --- tests (evidence in docs/evidence/) ----------------------------------------
app-test: ## Unit tests of the application
	cd app && python3 -m pytest -q

test-web: ## Web access through the ALB
	bash ./scripts/tests/test-web.sh

test-distribution: ## Requests spread over pods / nodes / AZs
	bash ./scripts/tests/test-distribution.sh

test-db-security: ## RDS unreachable from the Internet, reachable from the pods
	bash ./scripts/tests/test-db-security.sh

test-scaling: ## Change the ASG capacity, nodes join Kubernetes
	bash ./scripts/tests/test-scaling.sh

test-failover: ## Kill a worker under traffic, service stays up, ASG replaces it
	bash ./scripts/tests/test-failover.sh

test-all: ## Run every runtime test
	bash ./scripts/tests/run-all.sh
