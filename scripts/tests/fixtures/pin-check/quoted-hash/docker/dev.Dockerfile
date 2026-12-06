FROM golang:1.26-alpine
COPY versions.env /tmp/versions.env
# a ` #` inside quotes is not a comment: the install after it is read (#113 review F1)
RUN echo "see #1" && go install github.com/air-verse/air@latest
RUN echo 'step #2' && go install github.com/go-delve/delve/cmd/dlv@v1.27.2
