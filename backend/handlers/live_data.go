package handlers

import (
	"encoding/json"
	"math/rand"
	"net/http"
	"strconv"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gorilla/websocket"
	"github.com/sapience/newblink-backend/database"
)

var liveDataUpgrader = websocket.Upgrader{
	CheckOrigin: func(r *http.Request) bool { return true },
}

// LiveDataHandler manages telemetry ingest and live-data WebSocket.
type LiveDataHandler struct {
	DB       *database.DB
	mu       sync.Mutex
	simulate bool
	clients  map[*websocket.Conn]struct{}
}

// NewLiveDataHandler creates handler with client map.
func NewLiveDataHandler(db *database.DB) *LiveDataHandler {
	return &LiveDataHandler{DB: db, clients: make(map[*websocket.Conn]struct{})}
}

// Stats returns aggregate live data stats.
func (h *LiveDataHandler) Stats(c *gin.Context) {
	var count int
	var avgSpeed float64
	_ = h.DB.QueryRow(`SELECT COUNT(DISTINCT vehicle_id) FROM live_vehicle_data`).Scan(&count)
	_ = h.DB.QueryRow(`SELECT COALESCE(AVG(speed),0) FROM live_vehicle_data WHERE created_at > datetime('now', '-1 hour')`).Scan(&avgSpeed)
	c.JSON(http.StatusOK, gin.H{
		"active_vehicles": count,
		"total_entries":   count,
		"avg_speed":       avgSpeed,
		"simulating":      h.simulate,
	})
}

// Recent returns recent live entries.
func (h *LiveDataHandler) Recent(c *gin.Context) {
	rows, err := h.DB.Query(`
		SELECT l.id, l.vehicle_id, v.plate_number, l.latitude, l.longitude, l.speed,
		       l.driver_status, l.device_id, l.created_at
		FROM live_vehicle_data l
		JOIN vehicles v ON v.id = l.vehicle_id
		ORDER BY l.id DESC LIMIT 100`)
	if err != nil {
		c.JSON(http.StatusOK, gin.H{"data": []interface{}{}})
		return
	}
	defer rows.Close()
	var data []map[string]interface{}
	for rows.Next() {
		var id, vid int
		var plate, status, device, created string
		var lat, lng, speed float64
		_ = rows.Scan(&id, &vid, &plate, &lat, &lng, &speed, &status, &device, &created)
		data = append(data, map[string]interface{}{
			"id": id, "vehicle_id": strconv.Itoa(vid), "plate_number": plate,
			"lat": strconv.FormatFloat(lat, 'f', 6, 64),
			"long": strconv.FormatFloat(lng, 'f', 6, 64),
			"speed": speed, "driver_status": status, "device_id": device,
			"timestamp": created,
		})
	}
	if data == nil {
		data = []map[string]interface{}{}
	}
	c.JSON(http.StatusOK, gin.H{"data": data})
}

// Ingest stores GPS/telemetry from devices or forms.
func (h *LiveDataHandler) Ingest(c *gin.Context) {
	var req struct {
		VehicleID    int     `json:"vehicle_id"`
		Latitude     float64 `json:"latitude"`
		Longitude    float64 `json:"longitude"`
		Speed        float64 `json:"speed"`
		Acceleration float64 `json:"acceleration"`
		DriverStatus string  `json:"driver_status"`
		DeviceID     string  `json:"device_id"`
		OwnerID      int     `json:"owner_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid payload")
		return
	}
	now := database.NowUTC()
	var ownerID int
	_ = h.DB.QueryRow(`SELECT COALESCE(owner_id,0) FROM vehicles WHERE id = ?`, req.VehicleID).Scan(&ownerID)
	if req.OwnerID > 0 {
		ownerID = req.OwnerID
	}
	_, err := h.DB.Exec(`
		INSERT INTO live_vehicle_data (vehicle_id, owner_id, device_id, latitude, longitude, speed, acceleration, driver_status, created_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		req.VehicleID, ownerID, req.DeviceID, req.Latitude, req.Longitude, req.Speed, req.Acceleration, req.DriverStatus, now,
	)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to store")
		return
	}
	entry := map[string]interface{}{
		"type": "location", "vehicle_id": req.VehicleID, "owner_id": ownerID,
		"latitude": req.Latitude, "longitude": req.Longitude, "speed": req.Speed,
		"acceleration": req.Acceleration, "driver_status": req.DriverStatus,
		"device_id": req.DeviceID, "timestamp": now,
	}
	h.broadcast(entry)
	Success(c, entry)
}

func (h *LiveDataHandler) broadcast(msg map[string]interface{}) {
	b, _ := json.Marshal(msg)
	h.mu.Lock()
	defer h.mu.Unlock()
	for conn := range h.clients {
		_ = conn.WriteMessage(websocket.TextMessage, b)
	}
}

// WebSocket handles /api/live-data/ws connections.
func (h *LiveDataHandler) WebSocket(c *gin.Context) {
	conn, err := liveDataUpgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		return
	}
	h.mu.Lock()
	h.clients[conn] = struct{}{}
	h.mu.Unlock()
	defer func() {
		h.mu.Lock()
		delete(h.clients, conn)
		h.mu.Unlock()
		_ = conn.Close()
	}()
	for {
		if _, _, err := conn.ReadMessage(); err != nil {
			break
		}
	}
}

// SimulateStart begins demo telemetry.
func (h *LiveDataHandler) SimulateStart(c *gin.Context) {
	h.simulate = true
	go h.runSimulation()
	c.JSON(http.StatusOK, gin.H{"simulating": true})
}

// SimulateStop stops demo.
func (h *LiveDataHandler) SimulateStop(c *gin.Context) {
	h.simulate = false
	c.JSON(http.StatusOK, gin.H{"simulating": false})
}

// Clear removes live data rows.
func (h *LiveDataHandler) Clear(c *gin.Context) {
	_, _ = h.DB.Exec(`DELETE FROM live_vehicle_data`)
	SuccessMessage(c, "Cleared")
}

func (h *LiveDataHandler) runSimulation() {
	rng := rand.New(rand.NewSource(time.Now().UnixNano()))
	for h.simulate {
		var id int
		err := h.DB.QueryRow(`SELECT id FROM vehicles ORDER BY RANDOM() LIMIT 1`).Scan(&id)
		if err != nil {
			time.Sleep(2 * time.Second)
			continue
		}
		lat := 28.6 + rng.Float64()*0.1
		lng := 77.2 + rng.Float64()*0.1
		_, _ = h.DB.Exec(`
			INSERT INTO live_vehicle_data (vehicle_id, owner_id, device_id, latitude, longitude, speed, driver_status, created_at)
			VALUES (?, 0, 'sim', ?, ?, ?, 'Active', ?)`,
			id, lat, lng, rng.Float64()*80, database.NowUTC(),
		)
		h.broadcast(map[string]interface{}{
			"type": "location", "vehicle_id": id, "latitude": lat, "longitude": lng,
			"speed": rng.Float64() * 80, "driver_status": "Active", "timestamp": database.NowUTC(),
		})
		time.Sleep(2 * time.Second)
	}
}
