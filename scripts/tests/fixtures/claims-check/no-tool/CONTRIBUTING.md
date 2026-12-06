# Contributing

- Lint rules are CI-enforced (the `lint` job).
- The guard is CI-enforced (the `Go Lint` job runs `scripts/guard.sh`).
- Lint rules are blocking (`make lint`).

- Every function takes a context. CI-enforced.
