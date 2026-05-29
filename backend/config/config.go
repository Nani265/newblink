package config

import (
	"log"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/joho/godotenv"
)

// Config holds runtime configuration from environment variables.
type Config struct {
	Port          string
	DatabasePath  string
	JWTSecret     string
	JWTExpiry     time.Duration
	CORSOrigins   []string
	UploadDir     string
	AdminEmail    string
	AdminPassword string
	FleetEmail    string
	FleetPassword string
	STUNServers   []string
	TURNServer    string
	TURNServers   []string
	TURNUsername  string
	TURNPassword  string
	PublicBaseURL string
}

// Load reads .env (if present) and environment variables.
func Load() *Config {
	_ = godotenv.Load()

	jwtHours := getEnvInt("JWT_EXPIRY_HOURS", 72)
	cfg := &Config{
		Port:          getEnv("PORT", "8081"),
		DatabasePath:  getEnv("DATABASE_PATH", "./data/sapience.db"),
		JWTSecret:     getEnv("JWT_SECRET", "change-me-in-production"),
		JWTExpiry:     time.Duration(jwtHours) * time.Hour,
		UploadDir:     getEnv("UPLOAD_DIR", "./data/uploads"),
		AdminEmail:    getEnv("ADMIN_EMAIL", "admin@sapience.com"),
		AdminPassword: getEnv("ADMIN_PASSWORD", "admin123"),
		FleetEmail:    getEnv("FLEET_EMAIL", "fleet@sapience.com"),
		FleetPassword: getEnv("FLEET_PASSWORD", "fleet123"),
		TURNServer:    getEnvAllowEmpty("TURN_SERVER", ""),
		TURNUsername:  getEnv("TURN_USERNAME", ""),
		TURNPassword:  getEnv("TURN_PASSWORD", ""),
		PublicBaseURL: strings.TrimRight(getEnv("PUBLIC_BASE_URL", "http://localhost:8081"), "/"),
	}

	cors := getEnv("CORS_ORIGINS", "*")
	if cors == "*" {
		cfg.CORSOrigins = []string{"*"}
	} else {
		cfg.CORSOrigins = strings.Split(cors, ",")
	}

	cfg.STUNServers = splitList(getEnvAllowEmpty("STUN_SERVERS", "stun:stun.l.google.com:19302,stun:stun1.l.google.com:19302"))
	cfg.TURNServers = splitList(getEnvAllowEmpty("TURN_SERVERS", cfg.TURNServer))

	if cfg.JWTSecret == "change-me-in-production" {
		log.Println("WARNING: using default JWT_SECRET; set JWT_SECRET in production")
	}
	return cfg
}

func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func getEnvAllowEmpty(key, fallback string) string {
	if v, ok := os.LookupEnv(key); ok {
		return v
	}
	return fallback
}

func getEnvInt(key string, fallback int) int {
	if v := os.Getenv(key); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return fallback
}

func splitList(value string) []string {
	items := []string{}
	for _, item := range strings.Split(value, ",") {
		item = strings.TrimSpace(item)
		if item != "" {
			items = append(items, item)
		}
	}
	return items
}
