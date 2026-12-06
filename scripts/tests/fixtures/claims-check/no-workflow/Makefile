.PHONY: lint test-integration

## Run the linters
lint:
	golangci-lint run ./...

## Run the integration tests (not run in CI)
test-integration:
	go test -tags=integration ./...
