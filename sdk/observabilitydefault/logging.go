package observabilitydefault

import (
	"os"

	"github.com/TraumTech/paas-observability-sdk"
)

func logLevelFromEnv() observability.Level {
	switch os.Getenv(EnvLogLevel) {
	case "DEBUG":
		return observability.LevelDebug
	case "WARN":
		return observability.LevelWarn
	case "ERROR":
		return observability.LevelError
	default:
		return observability.LevelInfo
	}
}

func logEncodingFromEnv() observability.LogEncoding {
	switch os.Getenv(EnvLogEncoding) {
	case "PLAIN":
		return observability.LogEncodingPlain
	default:
		return observability.LogEncodingJSON
	}
}
