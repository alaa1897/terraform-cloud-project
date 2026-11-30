# Daily workflow on AWS Learner Lab:
#   make up    ENV=dev   -> init + apply everything (start of a work session)
#   make down  ENV=dev   -> destroy everything + verify nothing billable remains (END of every session)
#
# The bootstrap layer (state bucket + ECR) is created once with `make bootstrap` and never destroyed.

ENV        ?= dev
ENV_DIR    := environments/$(ENV)
TF         := terraform
STATE_BUCKET = $(shell $(TF) -chdir=bootstrap output -raw state_bucket_name 2>/dev/null)

.PHONY: help bootstrap fmt lint validate init plan up down check-billable secrets

help:
	@grep -E '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-16s %s\n", $$1, $$2}'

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

up: init ## Create the whole platform for ENV (timed)
	@start=$$(date +%s); \
	$(TF) -chdir=$(ENV_DIR) apply -input=false -auto-approve && \
	echo "Platform up in $$(( $$(date +%s) - start ))s" && \
	$(TF) -chdir=$(ENV_DIR) output

down: init ## Destroy the whole platform for ENV, then verify nothing billable is left
	@start=$$(date +%s); \
	$(TF) -chdir=$(ENV_DIR) destroy -input=false -auto-approve && \
	echo "Platform destroyed in $$(( $$(date +%s) - start ))s"
	./scripts/check-billable.sh

check-billable: ## List any billable resources still running in the region
	./scripts/check-billable.sh

secrets: ## Push the current Learner Lab credentials to GitHub Actions secrets
	./scripts/refresh-gh-secrets.sh
