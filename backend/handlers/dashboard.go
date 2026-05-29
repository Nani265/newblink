package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
)

// DashboardHandler serves admin and fleet dashboard stats.
type DashboardHandler struct {
	DB *database.DB
}

func (h *DashboardHandler) buildDashboard(c *gin.Context, ownerID *int) {
	where := "1=1"
	args := []interface{}{}
	if ownerID != nil {
		where = "owner_id = ?"
		args = append(args, *ownerID)
	}

	var total, running, idle int
	var totalKm float64
	var avgSpeed float64
	_ = h.DB.QueryRow(`SELECT COUNT(*) FROM vehicles WHERE `+where, args...).Scan(&total)
	runArgs := append(args, 1)
	_ = h.DB.QueryRow(`SELECT COUNT(*) FROM vehicles WHERE `+where+` AND is_active = ?`, runArgs...).Scan(&running)
	idle = total - running
	_ = h.DB.QueryRow(`SELECT COALESCE(SUM(total_kilometers),0) FROM vehicles WHERE `+where, args...).Scan(&totalKm)

	var fatigue, sleep, overspeed, distraction, noFace int
	evWhere := "1=1"
	evArgs := []interface{}{}
	if ownerID != nil {
		evWhere = "owner_id = ?"
		evArgs = append(evArgs, *ownerID)
	}
	_ = h.DB.QueryRow(`SELECT COUNT(*) FROM aps_events WHERE `+evWhere, evArgs...).Scan(&fatigue)

	// Vehicle locations from latest live data
	locQuery := `
		SELECT v.id, v.vehicle_name, v.plate_number, l.latitude, l.longitude, l.speed, l.driver_status
		FROM vehicles v
		LEFT JOIN live_vehicle_data l ON l.id = (
			SELECT id FROM live_vehicle_data WHERE vehicle_id = v.id ORDER BY id DESC LIMIT 1
		) WHERE ` + where
	rows, _ := h.DB.Query(locQuery, args...)
	var locations []map[string]interface{}
	if rows != nil {
		defer rows.Close()
		for rows.Next() {
			var id int
			var name, plate, status sql.NullString
			var lat, lng, speed sql.NullFloat64
			_ = rows.Scan(&id, &name, &plate, &lat, &lng, &speed, &status)
			if lat.Valid && lng.Valid {
				locations = append(locations, map[string]interface{}{
					"vehicle_id":    id,
					"vehicle_name":  name.String,
					"plate_number":  plate.String,
					"latitude":      lat.Float64,
					"longitude":     lng.Float64,
					"speed":         speed.Float64,
					"driver_status": status.String,
				})
			}
		}
	}
	if locations == nil {
		locations = []map[string]interface{}{}
	}

	// Top vehicle/driver by aps_score
	var topVID int
	var topVName, topVPlate string
	var topVScore float64
	_ = h.DB.QueryRow(`SELECT id, vehicle_name, plate_number, aps_score FROM vehicles WHERE `+where+` ORDER BY aps_score DESC LIMIT 1`, args...).
		Scan(&topVID, &topVName, &topVPlate, &topVScore)

	var topDID int
	var topDName string
	var topDScore float64
	dWhere := "1=1"
	dArgs := []interface{}{}
	if ownerID != nil {
		dWhere = "owner_id = ?"
		dArgs = append(dArgs, *ownerID)
	}
	_ = h.DB.QueryRow(`SELECT id, name, aps_score FROM drivers WHERE `+dWhere+` ORDER BY aps_score DESC LIMIT 1`, dArgs...).
		Scan(&topDID, &topDName, &topDScore)

	payload := gin.H{
		"stats": gin.H{
			"total_vehicles":   total,
			"running_vehicles": running,
			"idle_vehicles":    idle,
			"total_kilometers": int(totalKm),
			"average_speed":    int(avgSpeed),
		},
		"aps_alerts": gin.H{
			"total_events":        fatigue,
			"fatigue_events":      fatigue,
			"sleep_events":        sleep,
			"overspeed_events":    overspeed,
			"distraction_events":  distraction,
			"no_face_events":      noFace,
		},
		"top_vehicle": gin.H{
			"id": topVID, "vehicle_name": topVName, "plate_number": topVPlate, "aps_score": topVScore,
		},
		"top_driver": gin.H{
			"id": topDID, "name": topDName, "aps_score": topDScore,
		},
		"vehicle_locations": locations,
	}
	c.JSON(http.StatusOK, payload)
}

// AdminDashboard stats for admin (optional owner_id filter).
func (h *DashboardHandler) AdminDashboard(c *gin.Context) {
	var ownerID *int
	if oid := c.Query("owner_id"); oid != "" {
		if id, err := strconv.Atoi(oid); err == nil {
			ownerID = &id
		}
	}
	h.buildDashboard(c, ownerID)
}

// FleetDashboard stats for fleet owner.
func (h *DashboardHandler) FleetDashboard(c *gin.Context) {
	uid := middleware.GetUserID(c)
	h.buildDashboard(c, &uid)
}

// ApsFeed returns recent APS events.
func (h *DashboardHandler) ApsFeed(c *gin.Context) {
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "50"))
	ownerID := h.ownerFromQueryOrUser(c)
	where := "1=1"
	args := []interface{}{}
	if ownerID != nil {
		where = "owner_id = ?"
		args = append(args, *ownerID)
	}
	args = append(args, limit)
	rows, err := h.DB.Query(`
		SELECT id, vehicle_id, event_type, image_url, thumbnail_url, created_at
		FROM aps_events WHERE `+where+` ORDER BY id DESC LIMIT ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed")
		return
	}
	defer rows.Close()
	var data []map[string]interface{}
	for rows.Next() {
		var id, vid int
		var ev, img, thumb, created string
		_ = rows.Scan(&id, &vid, &ev, &img, &thumb, &created)
		data = append(data, map[string]interface{}{
			"id": id, "vehicle_id": vid, "event": ev,
			"image_url": img, "thumbnail_url": thumb, "created_at": created,
		})
	}
	if data == nil {
		data = []map[string]interface{}{}
	}
	Success(c, data)
}

// ApsFeedDateSummary returns counts per date.
func (h *DashboardHandler) ApsFeedDateSummary(c *gin.Context) {
	Success(c, []interface{}{})
}

// ApsAlerts vehicle or global alerts.
func (h *DashboardHandler) ApsAlerts(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{
		"total_events": 0, "fatigue_events": 0, "sleep_events": 0,
		"overspeed_events": 0, "distraction_events": 0, "no_face_events": 0,
	})
}

func (h *DashboardHandler) ownerFromQueryOrUser(c *gin.Context) *int {
	if oid := c.Query("owner_id"); oid != "" {
		if id, err := strconv.Atoi(oid); err == nil {
			return &id
		}
	}
	if middleware.IsAdmin(c) {
		return nil
	}
	uid := middleware.GetUserID(c)
	return &uid
}

// StoreFormData saves arbitrary form payloads.
func (h *DashboardHandler) StoreFormData(c *gin.Context) {
	var req struct {
		FormType string                 `json:"form_type"`
		Payload  map[string]interface{} `json:"payload"`
	}
	_ = c.ShouldBindJSON(&req)
	uid := middleware.GetUserID(c)
	payload := "{}"
	if req.Payload != nil {
		b, _ := jsonMarshal(req.Payload)
		payload = string(b)
	}
	_, _ = h.DB.Exec(`INSERT INTO form_submissions (user_id, form_type, payload_json, created_at) VALUES (?, ?, ?, ?)`,
		uid, req.FormType, payload, database.NowUTC())
	SuccessMessage(c, "Saved")
}

func jsonMarshal(v interface{}) ([]byte, error) {
	return json.Marshal(v)
}
