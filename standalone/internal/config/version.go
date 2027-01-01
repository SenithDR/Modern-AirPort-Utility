package config

// Version is the semantic version reported by tarmac-service version and the Web UI.
// Release builds override this value with -ldflags "-X .../config.Version=<tag>".
var Version = "1.2.0-alpha"
