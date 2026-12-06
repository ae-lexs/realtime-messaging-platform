# Contributing

- Lint rules are CI-enforced (the `lint` job).
- The guard is CI-enforced (the `Go Lint` job runs `scripts/guard.sh`).
- Lint rules are blocking (`make lint`).

- Layers are CI-enforced by go-arch-lint (the `lint` job).
