# Contributing

- Lint rules are CI-enforced (the `lint` job).
- The guard is CI-enforced (the `Go Lint` job runs `scripts/guard.sh`).
- Lint rules are blocking (`make lint`).

Naming follows Effective Go. Review-enforced.

- Distinguish blocking issues from suggestions <!-- claims-check: not-a-claim -->

<!-- claims-check: not-a-claim -->
- **CI-enforced**: tooling blocks the PR.

```
this is enforced in a code block
```
