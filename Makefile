# Makefile for Realtime Messaging Platform
# All targets delegate to Docker containers per ADR-014 (PR0-INV-1).
# No Go, buf, or lint tools are invoked directly on the host.

.PHONY: all dev down logs lint fmt test adr-check test-integration proto proto-lint proto-breaking openapi openapi-check build docker ci-local ci-fast check-no-aws clean help hooks hook-check secrets-scan script-test pr-body-check pr-title-check branch-name-check assignee-check govulncheck claims-check mktemp-check pin-check \
	terraform-fmt terraform-fmt-fix terraform-validate terraform-lint terraform-security terraform-docs terraform-docs-check \
	gcp-auth gcp-bootstrap-state deploy teardown schema-register schema-verify schema-test firestore-up firestore-test firestore-down \
	auth-up auth-test auth-negative-control auth-flow auth-down

# Default target
all: ci-local

# ============================================================================
# Development
# ============================================================================

## Start the health-only services with hot reload
dev:
	docker compose up --build

## Stop all services and remove volumes
down:
	docker compose down -v

## View logs (use SERVICE=name to filter)
logs:
	docker compose logs -f $(SERVICE)

# ============================================================================
# Code Quality (Docker-only per PR0-INV-1)
# ============================================================================

## Run linters (golangci-lint)
lint:
	docker compose run --rm toolbox \
		golangci-lint run ./...

## Run gofmt (format all Go files in-place)
fmt:
	docker compose run --rm toolbox \
		golangci-lint fmt

## Run the layer check: arch-go v1.7.0 (pinned in scripts/arch-check.sh) against arch-go.yml in a golang:1.26-bookworm container, as CI's Architecture job does (#87)
lint-arch:
	scripts/arch-check.sh

## Check that every "enforced", "CI-enforced", "checked" or "blocking" line in CONTRIBUTING.md and docs/standards/ names a CI job or a CI-run make target in backticks, as CI's claims-check job does (#89)
claims-check:
	scripts/claims-check.sh

## Check that no shell file outside scripts/lib/tmp.sh names the temp command, and that every helper call is one plain call alone on its line, as CI's shared-scripts job does (#116; host bash, git and awk)
mktemp-check:
	scripts/mktemp-check.sh

## Check that every tool install in docker/ and .github/workflows/ takes its version from versions.env (no @latest, no stable.txt), as CI's claims-check job does (#113)
pin-check:
	scripts/pin-check.sh

## Check that CLAUDE.md stays under 1,536 bytes and that every document it links to exists, as CI's claims-check job does (#155)
claude-md-check:
	scripts/claude-md-check.sh

## Run all linters
lint-all: lint lint-arch

# ============================================================================
# Testing (Docker-only per PR0-INV-1)
# ============================================================================

## Run unit tests with race detection (excludes cmd/ and gen/ from coverage)
test:
	docker compose run --rm toolbox \
		sh -c 'go test -race -v $$(go list ./... | grep -v -E "cmd/|gen/")'

## Run unit tests with coverage (excludes cmd/ and gen/ from coverage)
test-coverage:
	docker compose run --rm toolbox \
		sh -c 'go test -race -coverprofile=coverage.txt -covermode=atomic $$(go list ./... | grep -v -E "cmd/|gen/")'

## Run integration tests (requires infrastructure up)
test-integration:
	docker compose run --rm toolbox \
		go test -race -tags=integration -v ./...

# ============================================================================
# Proto (Docker-only per PR0-INV-1)
# ============================================================================

## Generate Go code and OpenAPI spec from proto files
proto:
	docker compose run --rm toolbox \
		sh -c "cd proto && buf dep update && buf generate && buf generate --template buf.gen.openapi.yaml --path messaging/v1/chatmgmt.proto"

## Check that api/v1/openapi.swagger.json is what proto/ generates at the versions.env pins (buf, protoc-gen-openapiv2, in a golang:1.26-bookworm container), as CI's proto job does (#140)
openapi-check:
	scripts/openapi-check.sh

## Regenerate api/v1/openapi.swagger.json at the versions.env pins, without buf dep update (#140)
openapi:
	scripts/openapi-check.sh --write

## Lint proto files
proto-lint:
	docker compose run --rm toolbox \
		sh -c "cd proto && buf lint"

## Check for breaking changes against main branch
proto-breaking:
	docker compose run --rm toolbox \
		sh -c "cd proto && buf breaking --against '../.git#branch=main,subdir=proto'"

# ============================================================================
# Build (Docker-only per PR0-INV-1)
# ============================================================================

## Build all service binaries
build:
	docker compose run --rm toolbox \
		go build -v ./cmd/...

## Build production Docker images
docker:
	docker build -f docker/gateway.Dockerfile -t messaging-gateway:latest .
	docker build -f docker/ingest.Dockerfile -t messaging-ingest:latest .
	docker build -f docker/fanout.Dockerfile -t messaging-fanout:latest .
	docker build -f docker/chatmgmt.Dockerfile -t messaging-chatmgmt:latest .

# ============================================================================
# CI (Docker-only per PR0-INV-1)
# ============================================================================

## Run full CI pipeline locally
ci-local: secrets-scan check-no-aws claims-check claude-md-check mktemp-check pin-check proto-lint lint lint-arch test build docker
	@echo "✅ CI pipeline passed"

## Run CI pipeline without Docker build (faster)
ci-fast: check-no-aws claims-check claude-md-check mktemp-check pin-check proto-lint lint lint-arch test
	@echo "✅ Fast CI passed"

## Gate: the substrate is GCP — no prior-substrate imports, calls or vocabulary outside docs/ (ADR-021)
check-no-aws:
	@./scripts/check-no-aws.sh

## Enable the versioned git hooks in .githooks/ (gitleaks on staged changes; once per clone)
hooks:
	git config core.hooksPath .githooks
	@echo "pre-commit hook enabled: gitleaks runs on staged changes"
	@scripts/hook-check.sh

## Warn if the hook this branch runs is older than main's (a branch cut from an old main runs that main's hook)
hook-check:
	scripts/hook-check.sh

## Check ADR amendments against main (decision-text edits need a versioned amendment), as CI does
adr-check:
	scripts/adr-amendment-check.sh origin/main HEAD

## Check a PR body against .github/pull_request_template.md, as CI does on every PR: BODY=<file> or PR=<number> (needs gh)
pr-body-check:
	@if [ -n "$(BODY)" ]; then scripts/pr-body-check.sh "$(BODY)"; \
	elif [ -n "$(PR)" ]; then f="$$(mktemp "$${TMPDIR:-/tmp}/rmp.XXXXXXXX")"; trap 'rm -f "$$f"' EXIT; \
	  gh pr view "$(PR)" --json body --jq .body >"$$f" && scripts/pr-body-check.sh "$$f"; \
	else echo "usage: make pr-body-check BODY=<file> | PR=<number>" >&2; exit 2; fi

## Check a PR title against CONTRIBUTING's types and scopes, as CI does on every PR: TITLE='<title>', TITLE_FILE=<file> or PR=<number> (needs gh)
pr-title-check:
	@f="$$(mktemp "$${TMPDIR:-/tmp}/rmp.XXXXXXXX")"; trap 'rm -f "$$f"' EXIT; \
	if [ -n "$(TITLE_FILE)" ]; then cp "$(TITLE_FILE)" "$$f"; \
	elif [ -n "$$TITLE" ]; then printf '%s' "$$TITLE" >"$$f"; \
	elif [ -n "$(PR)" ]; then gh pr view "$(PR)" --json title --jq .title >"$$f"; \
	else echo "usage: make pr-title-check TITLE='<title>' | TITLE_FILE=<file> | PR=<number>" >&2; exit 2; fi; \
	scripts/pr-title-check.sh "$$f"

## Check that a PR has an assignee, as CI does on every PR: ASSIGNEES_FILE=<file> (a JSON list of user objects) or PR=<number> (needs gh)
assignee-check:
	@f="$$(mktemp "$${TMPDIR:-/tmp}/rmp.XXXXXXXX")"; trap 'rm -f "$$f"' EXIT; \
	if [ -n "$(ASSIGNEES_FILE)" ]; then cp "$(ASSIGNEES_FILE)" "$$f"; \
	elif [ -n "$(PR)" ]; then gh pr view "$(PR)" --json assignees --jq .assignees >"$$f"; \
	else echo "usage: make assignee-check ASSIGNEES_FILE=<file> | PR=<number>" >&2; exit 2; fi; \
	scripts/assignee-check.sh "$$f"

## Scan for known vulnerabilities RMP code calls (govulncheck, pinned image; waivers in scripts/govulncheck-waivers.json), as CI does on every PR, push to main and weekly
govulncheck:
	scripts/govulncheck.sh

## Check a branch name against <type>/<issue>-<slug> (types from CONTRIBUTING.md), as CI does on every PR: the current branch, or BRANCH=<name>
## (CI sets BRANCH in the environment: make expands a $(...) given on its command line, and a git branch name may contain one)
branch-name-check:
	@b="$${BRANCH:-$$(git rev-parse --abbrev-ref HEAD)}"; scripts/branch-name-check.sh "$$b"

.PHONY: scan scan-staged

## Scan the full git history for secrets (gitleaks, .gitleaks.toml), as CI does
## (every check is a make target: ae-lexs/ai-software-factory#77, #114)
scan:
	scripts/gitleaks-scan.sh history

## Scan the staged changes for secrets, as the pre-commit hook does
scan-staged:
	scripts/gitleaks-scan.sh staged

## The same as make scan (the name ADR-014 and CONTRIBUTING have used)
secrets-scan: scan

## Test the scan guards, the stale-hook check, inspect.sh's impersonation and the PR body, PR title, branch-name, assignee, govulncheck, claims, CLAUDE.md and pin checks against fixtures, the temp-path lint rule (mktemp-check.test.sh), every temp path under a failing temp command (tmp.test.sh), the OTP wait the live flows use, with a stub kubectl (otp.test.sh), the OpenAPI check with a stub container (openapi-check.test.sh), the proto stub generation make deploy runs first, with a stub docker (proto-gen.test.sh), and that the pull request targets make their temp file under TMPDIR (pr-targets.test.sh) (host bash and git; those seven checks run their rules in Docker)
script-test:
	scripts/tests/gitleaks-scan.test.sh
	scripts/tests/hook-check.test.sh
	scripts/tests/inspect.test.sh
	scripts/tests/dashboard-check.test.sh
	scripts/tests/pr-body-check.test.sh
	scripts/tests/pr-title-check.test.sh
	scripts/tests/branch-name-check.test.sh
	scripts/tests/assignee-check.test.sh
	scripts/tests/govulncheck.test.sh
	scripts/tests/tmp.test.sh
	scripts/tests/mktemp-check.test.sh
	scripts/tests/claims-check.test.sh
	scripts/tests/claude-md-check.test.sh
	scripts/tests/arch-check.test.sh
	scripts/tests/pin-check.test.sh
	scripts/tests/versions.test.sh
	scripts/tests/check-entrypoints.test.sh
	scripts/tests/otp.test.sh
	scripts/tests/openapi-check.test.sh
	scripts/tests/proto-gen.test.sh
	scripts/tests/pr-targets.test.sh

# ============================================================================
# Terraform (Docker-only per PR0-INV-1)
# ============================================================================
# fmt/validate run in the toolbox (terraform 1.15.8); tflint/trivy use their
# dedicated images, matching the CI job versions.

TFLINT_IMAGE := ghcr.io/terraform-linters/tflint:v0.63.1
TRIVY_IMAGE := aquasec/trivy:0.59.1
TFDOCS_IMAGE := quay.io/terraform-docs/terraform-docs:0.19.0
TF_ENV := terraform/environments/dev

## Check Terraform formatting
terraform-fmt:
	docker compose run --rm toolbox terraform -chdir=terraform fmt -check -recursive

## Fix Terraform formatting
terraform-fmt-fix:
	docker compose run --rm toolbox terraform -chdir=terraform fmt -recursive

## Validate the dev Terraform configuration (no backend/credentials needed)
terraform-validate:
	docker compose run --rm toolbox sh -c \
		"terraform -chdir=$(TF_ENV) init -backend=false -input=false >/dev/null && terraform -chdir=$(TF_ENV) validate"

## Lint Terraform with tflint (google ruleset)
terraform-lint:
	docker run --rm -v "$(CURDIR)/terraform:/terraform" -w /terraform --entrypoint sh $(TFLINT_IMAGE) \
		-c "tflint --init --config /terraform/.tflint.hcl && tflint --recursive --config /terraform/.tflint.hcl"

## Security scan Terraform with trivy
terraform-security:
	docker run --rm -v "$(CURDIR)/terraform:/terraform" $(TRIVY_IMAGE) \
		config --severity HIGH,CRITICAL --exit-code 1 /terraform

## Generate module READMEs (inject inputs/outputs tables via terraform-docs)
terraform-docs:
	@for m in terraform/modules/*/; do \
		echo "==> $$m"; \
		docker run --rm -v "$(CURDIR):/work" -w /work $(TFDOCS_IMAGE) -c .terraform-docs.yml "$$m"; \
	done

## Verify module READMEs are current (CI gate — fails if a README is stale)
terraform-docs-check:
	@for m in terraform/modules/*/; do \
		docker run --rm -v "$(CURDIR):/work" -w /work $(TFDOCS_IMAGE) -c .terraform-docs.yml --output-check "$$m" || \
		{ echo "❌ $$m/README.md is stale — run: make terraform-docs"; exit 1; }; \
	done

# ============================================================================
# GCP deploy-and-destroy loop (M0.2) — requires: PROJECT_ID, BILLING_ACCOUNT_ID
# ============================================================================
# First-time setup: `make gcp-auth`, then `make gcp-bootstrap-state`.
# ALWAYS `make teardown` at end of session (ADR-021 Deployment Req 4).

## Authenticate gcloud + Application Default Credentials (interactive, one-time)
gcp-auth:
	docker compose run --rm toolbox sh -c "gcloud auth login && gcloud auth application-default login"

## Create the GCS Terraform state bucket (idempotent)
gcp-bootstrap-state:
	./scripts/bootstrap-terraform-state.sh

## Deploy base infra + four health services to GKE (FIRST CLOUD SPEND)
deploy:
	./scripts/deploy.sh

## Tear down everything (mandatory end-of-session step)
teardown:
	./scripts/teardown.sh

## Register proto/events/v1 in the Managed Kafka schema registry (needs PROJECT_ID)
schema-register:
	./scripts/schema.sh create
	./scripts/schema.sh register

## Read back what the schema registry holds for the event subjects
schema-verify:
	./scripts/schema.sh verify

## M0.3 gate: encode -> register -> decode against the live registry
schema-test:
	./scripts/schema.sh test

## Apply Firestore on its own (skips GKE/Kafka — needs PROJECT_ID, BILLING_ACCOUNT_ID)
firestore-up:
	./scripts/firestore.sh apply

## M1.1 gate: Firestore CRUD round-trip against the dev database
firestore-test:
	./scripts/firestore.sh test

## Destroy Firestore on its own (the TTL field delete takes ~6 min)
firestore-down:
	./scripts/firestore.sh destroy

## Apply Firestore + auth secrets and fill the keys (needs PROJECT_ID, BILLING_ACCOUNT_ID)
auth-up:
	./scripts/auth.sh apply

## M1.2 gate, part 1: Firestore auth semantics (conditional writes, transactions, concurrency)
auth-test:
	./scripts/auth.sh store

## RTM-04 negative control: does an empty query lock anything? (own log, does not touch the M1.2 evidence)
auth-negative-control:
	./scripts/auth.sh negative-control

## M1.2 gate, part 2: full OTP -> token -> refresh -> logout flow against the deployed pod (needs make deploy)
auth-flow:
	./scripts/auth.sh flow

## Destroy Firestore + auth secrets (the TTL field deletes take ~6 min)
auth-down:
	./scripts/auth.sh destroy

## Apply Firestore alone for the M1.3 apparatus (needs PROJECT_ID, BILLING_ACCOUNT_ID)
chat-up:
	./scripts/chat.sh apply

## M1.3 gate: chat creation + membership mutation against live Firestore
chat-test:
	./scripts/chat.sh store

## M1.3 negative control: does the direct-pair uniqueness argument hold without a sentinel?
chat-direct-pair:
	./scripts/chat.sh direct-pair

## M1.3 flow gate: CreateChat/GetChat/ListChats against the deployed pod (needs make deploy)
chat-flow:
	./scripts/chat.sh flow

## Destroy the M1.3 apparatus (Firestore only)
chat-down:
	./scripts/chat.sh destroy

# ============================================================================
# Utilities
# ============================================================================

## Run a command in the toolbox container
toolbox:
	docker compose run --rm toolbox $(CMD)

## Download Go dependencies
deps:
	docker compose run --rm toolbox \
		go mod download

## Tidy Go modules
tidy:
	docker compose run --rm toolbox \
		go mod tidy

## Clean build artifacts and caches
clean:
	docker compose down -v
	rm -rf tmp/ gen/ coverage.txt

## Display help
help:
	@echo "Realtime Messaging Platform - Makefile targets"
	@echo ""
	@echo "Development:"
	@echo "  make dev              Start the health-only services with hot reload"
	@echo "  make down             Stop all services and remove volumes"
	@echo "  make logs             View logs (SERVICE=name to filter)"
	@echo ""
	@echo "Code Quality:"
	@echo "  make lint             Run golangci-lint"
	@echo "  make fmt              Run gofmt on all Go files"
	@echo "  make lint-arch        Run the layer check (arch-go)"
	@echo "  make claims-check     Check that every enforcement claim in the docs names a CI job or make target"
	@echo "  make mktemp-check     Check that temp paths go only through scripts/lib/tmp.sh"
	@echo "  make pin-check        Check that every tool install takes its version from versions.env"
	@echo "  make lint-all         Run all linters"
	@echo ""
	@echo "Testing:"
	@echo "  make test             Run unit tests"
	@echo "  make test-coverage    Run tests with coverage"
	@echo "  make test-integration Run integration tests"
	@echo ""
	@echo "Proto:"
	@echo "  make proto            Generate Go code and the OpenAPI spec from protos (also runs buf dep update)"
	@echo "  make openapi          Regenerate api/v1/openapi.swagger.json at the versions.env pins"
	@echo "  make openapi-check    Check the committed OpenAPI spec is up to date, as CI does"
	@echo "  make proto-lint       Lint proto files"
	@echo "  make proto-breaking   Check for breaking changes"
	@echo ""
	@echo "Build:"
	@echo "  make build            Build service binaries"
	@echo "  make docker           Build production Docker images"
	@echo ""
	@echo "CI:"
	@echo "  make ci-local         Run full CI pipeline locally"
	@echo "  make ci-fast          Run fast CI (no Docker build)"
	@echo "  make check-no-aws     Assert the GCP substrate boundary (ADR-021)"
	@echo "  make scan             Scan the full git history for secrets (gitleaks; also make secrets-scan)"
	@echo "  make scan-staged      Scan the staged changes for secrets, as the pre-commit hook does"
	@echo "  make adr-check        Check ADR amendments against main (as CI does)"
	@echo "  make pr-body-check    Check a PR body against the template (BODY=<file> or PR=<n>; as CI does)"
	@echo "  make pr-title-check   Check a PR title against the types and scopes (TITLE=, TITLE_FILE= or PR=; as CI does)"
	@echo "  make branch-name-check  Check a branch name against <type>/<issue>-<slug> (current branch, or BRANCH=; as CI does)"
	@echo "  make assignee-check   Check that a PR has an assignee (ASSIGNEES_FILE= or PR=; as CI does)"
	@echo "  make hooks            Enable the gitleaks pre-commit hook (once per clone)"
	@echo "  make hook-check       Warn if this branch runs an older hook than main"
	@echo "  make script-test      Test the scan guards, stale-hook, inspect, dashboard, PR body, PR title, branch-name and assignee checks, and the OpenAPI check"
	@echo ""
	@echo "Terraform:"
	@echo "  make terraform-fmt      Check Terraform formatting"
	@echo "  make terraform-fmt-fix  Fix Terraform formatting"
	@echo "  make terraform-validate Validate Terraform configurations"
	@echo "  make terraform-lint     Lint with tflint"
	@echo "  make terraform-security Security scan with trivy"
	@echo "  make terraform-docs     Regenerate module READMEs (terraform-docs)"
	@echo ""
	@echo "GCP deploy-and-destroy (needs PROJECT_ID, BILLING_ACCOUNT_ID):"
	@echo "  make gcp-auth            Authenticate gcloud + ADC (one-time)"
	@echo "  make gcp-bootstrap-state Create the GCS Terraform state bucket"
	@echo "  make deploy              Deploy infra + health services to GKE"
	@echo "  make teardown            Destroy everything (end-of-session)"
	@echo "  make schema-register     Create the schema registry + publish events/v1"
	@echo "  make schema-verify       Show the registered event subjects"
	@echo "  make schema-test         Live encode/register/decode round-trip"
	@echo "  make firestore-up        Apply Firestore alone (no GKE/Kafka)"
	@echo "  make firestore-test      Live Firestore CRUD round-trip (M1.1 gate)"
	@echo "  make firestore-down      Destroy Firestore alone"
	@echo ""
	@echo "Utilities:"
	@echo "  make toolbox CMD=...  Run command in toolbox"
	@echo "  make deps             Download Go dependencies"
	@echo "  make tidy             Tidy Go modules"
	@echo "  make clean            Clean artifacts and caches"
