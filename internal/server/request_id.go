package server

import "net/http"

// withRequestID is a red-step stub (#78).
func withRequestID(h http.Handler) http.Handler { return h }
