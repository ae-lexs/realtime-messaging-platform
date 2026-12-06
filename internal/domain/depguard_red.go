package domain

// Red-first proof for #85: one import per depguard rule, each outside the
// package that rule allows. `make lint` must report all five. Removed in the
// green commit.
import (
	_ "cloud.google.com/go/firestore"           // depguard rule firestore must fire
	_ "cloud.google.com/go/secretmanager/apiv1" // depguard rule secretmanager must fire
	_ "github.com/redis/go-redis/v9"            // depguard rule go-redis must fire
	_ "github.com/twmb/franz-go/pkg/kgo"        // depguard rule franz-go-kgo must fire
	_ "github.com/twmb/franz-go/pkg/sr"         // depguard rule franz-go-sr must fire
)
