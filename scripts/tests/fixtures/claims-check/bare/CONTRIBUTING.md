# Contributing

- Lint rules are CI-enforced (the `lint` job).
- The guard is CI-enforced (the `Go Lint` job runs `scripts/guard.sh`).
- Lint rules are blocking (`make lint`).

- Imports are CI-enforced (depguard).
- The guard is CI-enforced (`scripts/guard.sh`).
- Integration tests are CI-enforced (`go test -tags=integration`).
- Integration tests are blocking: the Go Lint job runs them.
- Integration tests are blocking (`make test-integration`).
- Load tests are blocking (`make load`).
- Lint rules are checked by make lint.
- Unit tests are blocking (`go test -race ./...`).
