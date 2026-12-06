# Terraform Standards

This document defines Terraform conventions for the Realtime Messaging Platform. The principles mirror our Go standards: clarity over cleverness, explicit over implicit, minimal complexity for the current task.

For architecture, process, and CI/CD, see [CONTRIBUTING.md](../../CONTRIBUTING.md). For Go conventions, see [GO.md](GO.md).

---

## Invariants

These rules must never be violated. They are the Terraform equivalent of the Go Invariants section in the Go standards.

| Rule | Rationale | Enforcement |
|------|-----------|-------------|
| No credentials in code or `.tfvars` — ever | Secrets belong in GCP Secret Manager or CI environment variables | Code review, trivy |
| Every variable and output has a `description` | Self-documenting infrastructure; terraform-docs generates from these | tflint |
| Every variable has an explicit `type` | Catches misconfiguration at plan time, not apply time | tflint |
| Providers are configured only in `environments/`, never in `modules/` | Modules must be environment-agnostic | Code review |
| No hardcoded IDs, ARNs, or account numbers | Use variables, data sources, or outputs from other modules | Code review |
| `required_version` and `required_providers` in every root module | Prevents version drift across environments | tflint |
| `.terraform.lock.hcl` is committed to version control | Ensures reproducible provider installations across machines and CI | `.gitignore` config |
| State files (`.tfstate`) are never committed | State contains sensitive data in plaintext | `.gitignore` config |

## File Structure Per Module

Every Terraform module follows HashiCorp's standard layout:

```
terraform/modules/<module-name>/
├── main.tf           # Resources and data sources
├── variables.tf      # Input variables (REQUIRED then OPTIONAL, separated by comments)
├── outputs.tf        # Output values
├── versions.tf       # required_version + required_providers
└── README.md         # Module documentation (auto-generated via terraform-docs)
```

For modules with many resources, split `main.tf` into logical files named by concern:

```
terraform/modules/networking/
├── main.tf              # VPC, subnets, route tables
├── security_groups.tf   # Security group resources
├── endpoints.tf         # VPC endpoints
├── variables.tf
├── outputs.tf
└── versions.tf
```

**Root modules** (`environments/dev/`, `environments/prod/`) additionally contain:

| File | Purpose |
|------|---------|
| `backend.tf` | Remote state backend configuration (GCS) |
| `providers.tf` | Provider configuration with `default_labels` |
| `terraform.tfvars.example` | Example variable values (committed, never real secrets) |

## Root Module vs Child Module Conventions

**Child modules** (`terraform/modules/*`):
- Must NOT configure providers or backends
- Define `required_providers` version constraints (broad: `>= 6.0`)
- Expose flexible interfaces via variables with sensible defaults
- Export at least one output per resource created

**Root modules** (`terraform/environments/*`):
- Configure providers with `default_labels` and region
- Configure backend (GCS bucket; native object locking, no lock table)
- Pin providers to minor version (`~> 6.x`)
- Compose child modules — contain minimal inline resources
- Target < 100 resources per state file

## When to Create a Module

Create a module when:
- Resources form a logical unit with a clear purpose (e.g., "networking", "gke")
- The same pattern appears or will appear in 2+ environments
- You want to hide complexity behind a clean variable/output interface
- Resources share a security/IAM boundary

Do NOT create a module when:
- It would contain a single resource with pass-through variables
- The pattern exists only once and has no reuse potential
- It would create deep nesting (3+ module levels)

## Naming Conventions

**Terraform identifiers** — `snake_case`:
- Resource names: `google_container_cluster.main`
- Variable names: `master_authorized_cidr_blocks`
- Module references: `module.gke`
- Local values: `local.name_prefix`

**Cloud resource names** — `kebab-case` with project-environment prefix:

```
{project}-{environment}-{component}
messaging-dev-gke
messaging-dev-vpc
messaging-dev-subnet
```

**Resource naming within modules:**
- Use `main` if a module contains a single resource of that type: `google_compute_network.main`
- Use descriptive names when differentiating: `google_compute_subnetwork.public`, `google_compute_subnetwork.private`
- Never repeat the resource type in the name: `google_compute_instance.web`, not `google_compute_instance.web_instance`

## Variable Design

**Ordering within `variables.tf`:**

```hcl
# ─────────────────────────────────────────────
# REQUIRED VARIABLES (no defaults)
# ─────────────────────────────────────────────

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

# ─────────────────────────────────────────────
# OPTIONAL VARIABLES (have defaults)
# ─────────────────────────────────────────────

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}
```

Rules:
- Every variable MUST have `description` and `type` — CI-enforced via tflint in the `Terraform Validate` job (when `terraform/` changes)
- Use `validation` blocks for variables with constrained value sets
- Name boolean variables positively: `enable_container_insights`, not `disable_insights`
- Include units in numeric variable names: `timeout_seconds`, `disk_size_gb`
- Mark sensitive variables with `sensitive = true`
- Prefer concrete `object({...})` types over `map(any)` for structured inputs

## Output Design

- Every output MUST have a `description` — CI-enforced via tflint in the `Terraform Validate` job (when `terraform/` changes)
- Outputs MUST reference resource attributes, not input variables (ensures dependency graph)
- Mark sensitive outputs with `sensitive = true`
- Export at least one output per resource created in a module

## Variable Strategy

- No `terraform.tfvars` committed to version control. Review-enforced: `.gitignore` keeps them out of `git add`, but no check fails a commit that forces one in
- `terraform.tfvars.example` committed for documentation
- Per-environment values in `environments/{env}/terraform.tfvars.example`
- Sensitive values come from GCP Secret Manager, never from `.tfvars` files
- CI injects variables via `TF_VAR_*` environment variables or `-var-file`

## Labeling Strategy

GCP uses **labels** (not tags) for cost allocation. Label keys and values must be
lowercase, and may contain only letters, numbers, `-`, and `_`. All resources
carry these labels — applied via `default_labels` in the provider block:

| Label | Value | Purpose |
|-------|-------|---------|
| `project` | `messaging-platform` | Cost allocation, resource identification |
| `environment` | `dev`, `staging`, `prod` | Environment identification |
| `managed-by` | `terraform` | Distinguishes IaC-managed from manual resources |

```hcl
# environments/dev/providers.tf
provider "google" {
  project = var.project_id
  region  = var.region

  default_labels = {
    project     = var.project_name
    environment = var.environment
    managed-by  = "terraform"
  }
}
```

Not every GCP resource type supports labels; where unsupported, rely on the
resource-name prefix for identification. Additional labels may be added
per-resource as needed.

## State Management

**Remote backend:** GCS bucket with **native object-level locking** (no separate lock table, unlike S3 + DynamoDB). Object versioning enabled for state recovery; uniform bucket-level access and public-access prevention on. Encryption at rest is on by default (Google-managed keys).

**State isolation:** Separate state prefix per environment. Prefix pattern: `{environment}` (i.e. `dev/default.tfstate` under the bucket).

The bucket name is project-derived, so it is supplied at init via partial configuration rather than hardcoded (keeps project identifiers out of committed code). Bootstrap the bucket with `scripts/bootstrap-terraform-state.sh`.

```hcl
# environments/dev/backend.tf
terraform {
  backend "gcs" {}
}
```

```bash
terraform init \
  -backend-config="bucket=${PROJECT_ID}-tf-state" \
  -backend-config="prefix=dev"
```

**Cross-state references:** When one environment root needs outputs from another (rare for this project), use `terraform_remote_state` data sources. Prefer dedicated data sources over remote state for simple lookups.

**Access control:** Restrict state bucket access to CI/CD service accounts and infrastructure admins. Never use owner/organization-admin credentials for routine Terraform operations.

## Versioning & Pinning

**Terraform version:** Bounded range in every root module:

```hcl
terraform {
  required_version = ">= 1.9.0, < 2.0.0"
}
```

**Provider versions:**
- Root modules: pessimistic constraint — `~> 6.0`
- Child modules: broader constraint — `>= 6.0`

Every module (root and child) declares `required_version`; tflint's
`terraform_required_version` rule enforces this in all modules, not only roots.

```hcl
# modules/*/versions.tf — broad provider constraint
terraform {
  required_version = ">= 1.9.0, < 2.0.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0"
    }
  }
}

# environments/*/versions.tf — pinned to major, lock file pins exact
terraform {
  required_version = ">= 1.9.0, < 2.0.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}
```

**Lock file:** `.terraform.lock.hcl` is committed to version control. Run `terraform init -upgrade` deliberately and review lock file changes in PRs.

## Module Versioning

Terraform modules in `terraform/modules/` are internal and consumed via relative paths — not versioned independently. The source of truth is the current commit on `main`. If modules are later extracted to a shared registry, they will be pinned by semantic version.

External registry modules (if used): always specify `version`. Git-sourced modules: pin to a tag (`?ref=v1.2.3`), never a branch.

## Code Quality

**`for_each` vs `count`:**
- Use `for_each` with maps/sets for multiple resources with distinct identities
- Use `count` only for simple boolean toggles (0 or 1): `count = var.create_resource ? 1 : 0`
- Never use `count > 1` with distinct configurations — index shifts cause cascading resource recreation

**Lifecycle management:**
- `prevent_destroy` on stateful resources (Cloud SQL instances, GCS state buckets) in **persistent** environments. The deploy-and-destroy lab (ADR-021) is the deliberate exception: the GKE cluster sets `deletion_protection = false` so the mandatory end-of-session `terraform destroy` is never blocked.
- `create_before_destroy` for zero-downtime replacements
- Use `ignore_changes` sparingly and always on specific attributes, never `all`

**Data sources:**
- Use data sources to look up existing infrastructure (project number, billing account, available zones)
- Never hardcode project IDs, project numbers, or region-specific values

**Locals:**
- Use `locals` to name complex expressions and avoid repetition
- Prefer `locals` over repeated inline expressions

## Security

**Provider credentials:** never in code. Hierarchy (most to least preferred):
1. Workload Identity Federation (CI/CD)
2. Attached service accounts / Workload Identity (GKE, Cloud Run)
3. Application Default Credentials via `gcloud auth application-default login` (local development)
4. Static service-account key files in the provider block — **NEVER**

**Pre-apply security scanning:** `trivy config .` (successor to tfsec) runs in CI and blocks PRs on high/critical findings. See [CI/CD Pipeline](../../CONTRIBUTING.md#cicd-pipeline).

**State file security:** Encrypted at rest (GCS default encryption), access restricted to CI/CD service accounts and admins, never committed to git.

## Validation Tooling

```
make terraform-fmt        # terraform fmt -check -recursive (CI)
make terraform-fmt-fix    # terraform fmt -recursive (local fix)
make terraform-validate   # terraform init -backend=false && terraform validate
make terraform-lint       # tflint --recursive
make terraform-security   # trivy config terraform/
```

All Terraform tooling runs in Docker. No local Terraform installation required.

**tflint configuration** (`.tflint.hcl` at repo root):
- `terraform_naming_convention` — enforces `snake_case`
- `terraform_documented_variables` — requires `description` on all variables
- `terraform_documented_outputs` — requires `description` on all outputs
- `terraform_standard_module_structure` — validates file layout
- `terraform_required_version` — requires `required_version` in every module
- google ruleset — GCP-specific best practices

## Documentation

Module READMEs are auto-generated via [terraform-docs](https://github.com/terraform-docs/terraform-docs). Each module README includes:

- Module description and purpose
- Usage example
- Auto-generated inputs/outputs tables (via `<!-- BEGIN_TF_DOCS -->` markers)
- Prerequisites and dependencies on other modules

`terraform-docs` runs as a pre-commit hook or CI check. Stale READMEs block PRs.
