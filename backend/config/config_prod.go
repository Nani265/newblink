package config

// IsProduction reports ENV=production (optional helper).
func (c *Config) IsProduction() bool {
	return getEnv("ENV", "development") == "production"
}
