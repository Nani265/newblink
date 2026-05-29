package middleware

import (
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/config"
)

// CORS allows browser clients (Flutter web on :8080 → API on :8081).
// Browsers reject Allow-Origin: * together with Allow-Credentials: true,
// so we reflect the request Origin when it is allowed.
func CORS(cfg *config.Config) gin.HandlerFunc {
	return func(c *gin.Context) {
		origin := c.GetHeader("Origin")

		if origin != "" && originAllowed(cfg, origin) {
			c.Header("Access-Control-Allow-Origin", origin)
			c.Header("Vary", "Origin")
			c.Header("Access-Control-Allow-Credentials", "true")
		} else if origin == "" {
			c.Header("Access-Control-Allow-Origin", "*")
		}

		c.Header("Access-Control-Allow-Headers", "Content-Type, Authorization, Accept")
		c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")

		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(204)
			return
		}
		c.Next()
	}
}

func originAllowed(cfg *config.Config, origin string) bool {
	for _, o := range cfg.CORSOrigins {
		o = strings.TrimSpace(o)
		if o == "*" || strings.EqualFold(o, origin) {
			return true
		}
	}
	// Dev-friendly defaults for local Flutter web
	if len(cfg.CORSOrigins) == 1 && cfg.CORSOrigins[0] == "*" {
		if strings.HasPrefix(origin, "http://localhost:") ||
			strings.HasPrefix(origin, "http://127.0.0.1:") {
			return true
		}
	}
	return false
}
