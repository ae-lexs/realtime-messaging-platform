# CLAUDE.md

A distributed-systems lab: a realtime messaging platform in Go on GCP ([README](README.md)). Rules live in [CONTRIBUTING.md](CONTRIBUTING.md); factory work follows the [AI Software Factory](https://github.com/ae-lexs/ai-software-factory) flow. Read a document when the task needs it, not up front.

## When you change...
- Go: [GO.md](docs/standards/GO.md)
- Terraform: [TERRAFORM.md](docs/standards/TERRAFORM.md)
- Scope or a milestone: [EXECUTION_PLAN.md](docs/EXECUTION_PLAN.md)
- Config, errors, clock: [PR0-DECISIONS.md](docs/tbd/PR0-DECISIONS.md)
- Anything: the [ADRs](docs/adr/) it touches, via the plan's traceability matrix

## Rules
- No local Go: `make lint`, `make test`, `make ci-local` run in Docker; ad hoc: `docker compose -f docker-compose.yaml -f docker-compose.dev.yaml run --rm toolbox <cmd>`.
- Before each commit: lint and test pass; layers domain <- app <- port/adapter; wrap errors (`fmt.Errorf("ctx: %w", err)`) or handle them, never both or neither; I/O takes `context.Context` first; tests and observability ship with the code.
- Conventional Commits; each commit a working unit.
- Read the relevant docs before proposing; research when asked about practice. Plan first when a change spans files, adds a pattern or makes an architecture choice; surface decisions early; cite the ADR, CONTRIBUTING section or plan criterion that governs it. Skip it for trivial fixes.
- No stubs: code that exists is called and tested. Flag an ADR conflict, never work around it. No over-engineering.
