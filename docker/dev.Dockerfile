# Development Dockerfile with Go, tools, Air for hot reload, and Delve for debugging.
# Used by docker-compose.dev.yaml for local development.

FROM golang:1.26-alpine AS base

# Install build dependencies (build-base + binutils provide gcc/ld for CGO/race detector)
RUN apk add --no-cache git make curl build-base binutils-gold

# Tool versions: one file for the repo (#113). Every RUN that installs a tool
# sources it; `make pin-check` refuses an install that doesn't.
COPY versions.env /tmp/versions.env

# Install Air for hot reload
RUN . /tmp/versions.env && go install github.com/air-verse/air@${AIR_VERSION}

# Install Delve for debugging
RUN . /tmp/versions.env && go install github.com/go-delve/delve/cmd/dlv@${DELVE_VERSION}

# Install golangci-lint v2 (built from source to match Go 1.26)
RUN . /tmp/versions.env && go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@${GOLANGCI_LINT_VERSION}

# Install buf and protoc plugins for proto generation
RUN . /tmp/versions.env && \
    go install github.com/bufbuild/buf/cmd/buf@${BUF_VERSION} && \
    go install google.golang.org/protobuf/cmd/protoc-gen-go@${PROTOC_GEN_GO_VERSION} && \
    go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@${PROTOC_GEN_GO_GRPC_VERSION} && \
    go install github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-grpc-gateway@${PROTOC_GEN_GRPC_GATEWAY_VERSION} && \
    go install github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-openapiv2@${PROTOC_GEN_OPENAPIV2_VERSION}

# Install arch-go. scripts/arch-check.sh installs the same ARCH_GO_VERSION for
# the layer check.
RUN . /tmp/versions.env && go install github.com/arch-go/arch-go@${ARCH_GO_VERSION}

WORKDIR /app

# Copy go.mod first for better caching
COPY go.mod go.sum* ./
RUN go mod download

# Copy source code
COPY . .

# Default command runs Air (overridden by docker-compose per service)
CMD ["air"]
