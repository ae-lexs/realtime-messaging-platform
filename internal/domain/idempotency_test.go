package domain_test

import (
	"testing"
	"time"

	"github.com/stretchr/testify/assert"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

// TestValidateIdempotencyKey: ADR-006 §10.2 requires a UUIDv4, and §10.4
// rejects anything else with 400. uuid.Parse alone accepts every version.
func TestValidateIdempotencyKey(t *testing.T) {
	valid := []string{
		"9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14",
		"9B2F6C1E-4A7D-4E3B-8F21-6D5C0A9E7B14",
	}
	for _, key := range valid {
		assert.NoError(t, domain.ValidateIdempotencyKey(key), key)
	}

	invalid := map[string]string{
		"empty":       "",
		"garbage":     "not-a-uuid",
		"version 1":   "c232ab00-9414-11ec-b3c8-9f6bdeced846",
		"version 7":   "018f3c4e-7b2a-7c3d-9e4f-0a1b2c3d4e5f",
		"nil uuid":    "00000000-0000-0000-0000-000000000000",
		"no hyphens":  "9b2f6c1e4a7d4e3b8f216d5c0a9e7b14",
		"braces":      "{9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14}",
		"urn prefix":  "urn:uuid:9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14",
		"bad variant": "9b2f6c1e-4a7d-4e3b-cf21-6d5c0a9e7b14",
	}
	for name, key := range invalid {
		err := domain.ValidateIdempotencyKey(key)
		assert.ErrorIs(t, err, domain.ErrInvalidInput, name)
	}
}

func TestIdempotencyKeyLifetimeIs24Hours(t *testing.T) {
	assert.Equal(t, 24*time.Hour, domain.IdempotencyKeyLifetime) // ADR-006 §10.2
}
