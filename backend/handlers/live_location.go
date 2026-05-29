package handlers

import (
	"database/sql"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
)

// LiveLocationHandler stores and returns the latest GPS point per vehicle.
type LiveLocationHandler struct {
	DB *database.DB
}

// NewLiveLocationHandler creates a live-location handler.
func NewLiveLocationHandler(db *database.DB) *LiveLocationHandler {
	return &LiveLocationHandler{DB: db}
}

// Update receives GPS from the phone streaming page.
func (h *LiveLocationHandler) Update(c *gin.Context) {
	var payload map[string]interface{}
	if err := c.ShouldBindJSON(&payload); err != nil {
		Error(c, http.StatusBadRequest, "Invalid payload")
		return
	}

	vehicleID := valueString(payload["vehicle_id"])
	if vehicleID == "" {
		Error(c, http.StatusBadRequest, "vehicle_id is required")
		return
	}
	lat, ok := valueFloat(payload["latitude"])
	if !ok {
		Error(c, http.StatusBadRequest, "latitude is required")
		return
	}
	lng, ok := valueFloat(payload["longitude"])
	if !ok {
		Error(c, http.StatusBadRequest, "longitude is required")
		return
	}

	speed, _ := valueFloat(payload["speed"])
	accuracy, _ := valueFloat(payload["accuracy"])
	streamID := valueString(payload["stream_id"])
	deviceID := valueString(payload["device_id"])
	timestamp := valueString(payload["timestamp"])
	if timestamp == "" {
		timestamp = database.NowUTC()
	}
	status := valueString(payload["status"])
	if status == "" {
		status = "online"
	}
	now := database.NowUTC()

	_, err := h.DB.Exec(`
		INSERT INTO live_locations (
			vehicle_id, stream_id, device_id, latitude, longitude, speed,
			accuracy, timestamp, status, created_at, updated_at
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
		ON CONFLICT(vehicle_id) DO UPDATE SET
			stream_id = excluded.stream_id,
			device_id = excluded.device_id,
			latitude = excluded.latitude,
			longitude = excluded.longitude,
			speed = excluded.speed,
			accuracy = excluded.accuracy,
			timestamp = excluded.timestamp,
			status = excluded.status,
			updated_at = excluded.updated_at`,
		vehicleID, streamID, deviceID, lat, lng, speed, accuracy, timestamp, status, now, now,
	)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to update live location")
		return
	}

	h.storeLegacyLiveVehicleData(vehicleID, deviceID, lat, lng, speed, timestamp)

	Success(c, h.locationResponse(vehicleID, streamID, deviceID, lat, lng, speed, accuracy, timestamp, status, now))
}

// GetVehicle returns the latest location for a single vehicle_id.
func (h *LiveLocationHandler) GetVehicle(c *gin.Context) {
	vehicleID := c.Param("vehicle_id")
	if vehicleID == "" {
		Error(c, http.StatusBadRequest, "vehicle_id is required")
		return
	}

	if !h.canAccessVehicleID(c, vehicleID) {
		Error(c, http.StatusForbidden, "Forbidden")
		return
	}

	var streamID, deviceID, timestamp, status, updatedAt string
	var lat, lng, speed, accuracy float64
	err := h.DB.QueryRow(`
		SELECT stream_id, device_id, latitude, longitude, speed, accuracy,
		       timestamp, status, updated_at
		FROM live_locations
		WHERE vehicle_id = ?`, vehicleID).
		Scan(&streamID, &deviceID, &lat, &lng, &speed, &accuracy, &timestamp, &status, &updatedAt)
	if err == sql.ErrNoRows {
		Success(c, nil)
		return
	}
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load live location")
		return
	}

	Success(c, h.locationResponse(vehicleID, streamID, deviceID, lat, lng, speed, accuracy, timestamp, status, updatedAt))
}

func (h *LiveLocationHandler) canAccessVehicleID(c *gin.Context, vehicleID string) bool {
	if middleware.IsAdmin(c) {
		return true
	}

	uid := middleware.GetUserID(c)
	if uid == 0 {
		return false
	}

	var ownerID sql.NullInt64
	err := h.DB.QueryRow(`
		SELECT owner_id FROM vehicles
		WHERE CAST(id AS TEXT) = ? OR vehicle_code = ?
		LIMIT 1`, vehicleID, vehicleID).Scan(&ownerID)
	if err == sql.ErrNoRows {
		return false
	}
	if err != nil || !ownerID.Valid {
		return false
	}
	return int(ownerID.Int64) == uid
}

func (h *LiveLocationHandler) storeLegacyLiveVehicleData(vehicleID, deviceID string, lat, lng, speed float64, timestamp string) {
	id, err := strconv.Atoi(vehicleID)
	if err != nil {
		return
	}
	var ownerID int
	if err := h.DB.QueryRow(`SELECT COALESCE(owner_id, 0) FROM vehicles WHERE id = ?`, id).Scan(&ownerID); err != nil {
		return
	}
	_, _ = h.DB.Exec(`
		INSERT INTO live_vehicle_data (
			vehicle_id, owner_id, device_id, latitude, longitude, speed,
			acceleration, driver_status, created_at
		) VALUES (?, ?, ?, ?, ?, ?, 0, 'Active', ?)`,
		id, ownerID, deviceID, lat, lng, speed, timestamp,
	)
}

func (h *LiveLocationHandler) locationResponse(vehicleID, streamID, deviceID string, lat, lng, speed, accuracy float64, timestamp, status, updatedAt string) map[string]interface{} {
	effectiveStatus := status
	if isStale(timestamp) {
		effectiveStatus = "offline"
	}

	driverStatus := "Active"
	vehicleStatus := "Running"
	if effectiveStatus != "online" {
		driverStatus = "Idle"
		vehicleStatus = "Idle"
	}

	data := map[string]interface{}{
		"vehicle_id":     responseVehicleID(vehicleID),
		"stream_id":      streamID,
		"device_id":      deviceID,
		"latitude":       lat,
		"longitude":      lng,
		"speed":          speed,
		"accuracy":       accuracy,
		"timestamp":      timestamp,
		"status":         effectiveStatus,
		"driver_status":  driverStatus,
		"vehicle_status": vehicleStatus,
		"direction":      0,
		"updated_at":     updatedAt,
	}
	return data
}

func valueString(value interface{}) string {
	switch v := value.(type) {
	case string:
		return v
	case float64:
		if v == float64(int64(v)) {
			return strconv.FormatInt(int64(v), 10)
		}
		return strconv.FormatFloat(v, 'f', -1, 64)
	case int:
		return strconv.Itoa(v)
	case int64:
		return strconv.FormatInt(v, 10)
	default:
		return ""
	}
}

func valueFloat(value interface{}) (float64, bool) {
	switch v := value.(type) {
	case float64:
		return v, true
	case int:
		return float64(v), true
	case int64:
		return float64(v), true
	case string:
		n, err := strconv.ParseFloat(v, 64)
		return n, err == nil
	default:
		return 0, false
	}
}

func responseVehicleID(vehicleID string) interface{} {
	if id, err := strconv.Atoi(vehicleID); err == nil {
		return id
	}
	return vehicleID
}

func isStale(timestamp string) bool {
	if timestamp == "" {
		return true
	}
	t, err := time.Parse(time.RFC3339, timestamp)
	if err != nil {
		return false
	}
	return time.Since(t) > 2*time.Minute
}
