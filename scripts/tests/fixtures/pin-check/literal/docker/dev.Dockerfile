FROM golang:1.26-alpine
COPY versions.env /tmp/versions.env
# a comment about @latest is not read
RUN . /tmp/versions.env && go install github.com/bufbuild/buf/cmd/buf@${BUF_VERSION}
RUN go install -v github.com/air-verse/air@v1.67.4
