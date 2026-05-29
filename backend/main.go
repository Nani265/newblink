package main

import (
	"log"
	"os"
	"path/filepath"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/config"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/handlers"
	"github.com/sapience/newblink-backend/routes"
	"github.com/sapience/newblink-backend/webrtc"
	"github.com/sapience/newblink-backend/websocket"
)

func main() {
	cfg := config.Load()

	if err := os.MkdirAll(filepath.Dir(cfg.DatabasePath), 0o755); err != nil {
		log.Fatal(err)
	}
	if err := os.MkdirAll(cfg.UploadDir, 0o755); err != nil {
		log.Fatal(err)
	}

	db, err := database.Connect(cfg.DatabasePath)
	if err != nil {
		log.Fatalf("database: %v", err)
	}
	defer db.Close()

	if err := db.SeedDefaultUsers(cfg.AdminEmail, cfg.AdminPassword, cfg.FleetEmail, cfg.FleetPassword); err != nil {
		log.Fatalf("seed: %v", err)
	}
	if err := db.SeedDemoVehicles(cfg.FleetEmail); err != nil {
		log.Fatalf("seed vehicles: %v", err)
	}

	if cfg.IsProduction() {
		gin.SetMode(gin.ReleaseMode)
	}
	_ = cfg.IsProduction // reserved for future use

	wsHub := websocket.NewHub(cfg)
	rtcHub := webrtc.NewHub(cfg)
	liveHandler := handlers.NewLiveDataHandler(db)

	r := gin.Default()
	routes.Setup(r, cfg, db, wsHub, rtcHub, liveHandler)

	log.Printf("Sapience API listening on :%s (db=%s)", cfg.Port, cfg.DatabasePath)
	log.Printf("Phone stream URL: %s/stream?room=default", cfg.PublicBaseURL)
	log.Printf("WebRTC signaling: %s/api/webrtc/signaling", cfg.PublicBaseURL)
	if err := r.Run(":" + cfg.Port); err != nil {
		log.Fatal(err)
	}
}
