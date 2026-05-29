package handlers

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
)

func TestLiveLocationUpdateAndGetVehicle(t *testing.T) {
	gin.SetMode(gin.TestMode)

	db, err := database.Connect(filepath.Join(t.TempDir(), "test.db"))
	if err != nil {
		t.Fatalf("connect db: %v", err)
	}
	defer db.Close()

	handler := NewLiveLocationHandler(db)
	router := gin.New()
	router.POST("/api/live-location/update", handler.Update)
	router.GET("/api/live-location/vehicle/:vehicle_id", func(c *gin.Context) {
		c.Set("userRole", "admin")
		handler.GetVehicle(c)
	})

	postJSON(t, router, "/api/live-location/update", map[string]interface{}{
		"vehicle_id": "VEH001",
		"stream_id":  "stream_123",
		"device_id":  "device_001",
		"latitude":   12.9716,
		"longitude":  77.5946,
		"speed":      45.5,
		"accuracy":   10,
		"timestamp":  "2026-05-29T10:30:00Z",
	})
	postJSON(t, router, "/api/live-location/update", map[string]interface{}{
		"vehicle_id": "VEH001",
		"stream_id":  "stream_123",
		"device_id":  "device_001",
		"latitude":   13.0001,
		"longitude":  77.7002,
		"speed":      50.25,
		"accuracy":   8,
		"timestamp":  "2026-05-29T10:31:00Z",
	})

	var count int
	if err := db.QueryRow(`SELECT COUNT(*) FROM live_locations WHERE vehicle_id = ?`, "VEH001").Scan(&count); err != nil {
		t.Fatalf("count live_locations: %v", err)
	}
	if count != 1 {
		t.Fatalf("expected one latest row for vehicle, got %d", count)
	}

	recorder := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, "/api/live-location/vehicle/VEH001", nil)
	router.ServeHTTP(recorder, req)
	if recorder.Code != http.StatusOK {
		t.Fatalf("GET status = %d, body = %s", recorder.Code, recorder.Body.String())
	}

	var response struct {
		Success bool `json:"success"`
		Data    struct {
			VehicleID string  `json:"vehicle_id"`
			Latitude  float64 `json:"latitude"`
			Longitude float64 `json:"longitude"`
			Speed     float64 `json:"speed"`
			Status    string  `json:"status"`
		} `json:"data"`
	}
	if err := json.Unmarshal(recorder.Body.Bytes(), &response); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	if !response.Success {
		t.Fatal("expected success response")
	}
	if response.Data.VehicleID != "VEH001" {
		t.Fatalf("vehicle_id = %q", response.Data.VehicleID)
	}
	if response.Data.Latitude != 13.0001 || response.Data.Longitude != 77.7002 {
		t.Fatalf("expected latest coordinates, got %f,%f", response.Data.Latitude, response.Data.Longitude)
	}
	if response.Data.Speed != 50.25 {
		t.Fatalf("expected latest speed, got %f", response.Data.Speed)
	}
	if response.Data.Status != "online" {
		t.Fatalf("expected online status, got %q", response.Data.Status)
	}
}

func postJSON(t *testing.T, router *gin.Engine, path string, payload map[string]interface{}) {
	t.Helper()

	body, err := json.Marshal(payload)
	if err != nil {
		t.Fatalf("marshal payload: %v", err)
	}

	recorder := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodPost, path, bytes.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(recorder, req)
	if recorder.Code != http.StatusOK {
		t.Fatalf("POST status = %d, body = %s", recorder.Code, recorder.Body.String())
	}
}
