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
			"total_events":       fatigue,
			"fatigue_events":     fatigue,
			"sleep_events":       sleep,
			"overspeed_events":   overspeed,
			"distraction_events": distraction,
			"no_face_events":     noFace,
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
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	if limit < 1 || limit > 200 {
		limit = 50
	}
	if page < 1 {
		page = 1
	}
	offset := (page - 1) * limit

	ownerID := h.ownerFromQueryOrUser(c)
	where := "1=1"
	args := []interface{}{}
	if ownerID != nil {
		where += " AND e.owner_id = ?"
		args = append(args, *ownerID)
	}

	if start := c.Query("start_date"); start != "" {
		where += " AND substr(e.created_at, 1, 10) >= ?"
		args = append(args, start)
	}
	if end := c.Query("end_date"); end != "" {
		where += " AND substr(e.created_at, 1, 10) <= ?"
		args = append(args, end)
	}

	args = append(args, limit, offset)
	rows, err := h.DB.Query(`
		SELECT e.id, e.vehicle_id, e.driver_id, e.event_type, e.image_url, e.thumbnail_url,
		       e.latitude, e.longitude, e.created_at, v.vehicle_name, v.plate_number
		FROM aps_events e
		LEFT JOIN vehicles v ON v.id = e.vehicle_id
		WHERE `+where+` ORDER BY e.id DESC LIMIT ? OFFSET ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed")
		return
	}
	defer rows.Close()
	var data []map[string]interface{}
	for rows.Next() {
		var id int
		var vehicleID, driverID sql.NullInt64
		var ev string
		var img, thumb, created, vehicleName, plateNumber sql.NullString
		var lat, lng sql.NullFloat64
		_ = rows.Scan(&id, &vehicleID, &driverID, &ev, &img, &thumb, &lat, &lng, &created, &vehicleName, &plateNumber)

		item := map[string]interface{}{
			"id":            id,
			"event":         ev,
			"driver_status": ev,
			"image_url":     img.String,
			"thumbnail_url": thumb.String,
			"created_at":    created.String,
			"captured_at":   created.String,
			"speed":         0,
			"is_gif":        false,
			"frame_count":   0,
			"vehicle_name":  vehicleName.String,
			"plate_number":  plateNumber.String,
		}
		if vehicleID.Valid {
			item["vehicle_id"] = vehicleID.Int64
		}
		if driverID.Valid {
			item["driver_id"] = driverID.Int64
		}
		if lat.Valid {
			item["latitude"] = lat.Float64
		}
		if lng.Valid {
			item["longitude"] = lng.Float64
		}
		data = append(data, map[string]interface{}{
			"id":            item["id"],
			"vehicle_id":    item["vehicle_id"],
			"driver_id":     item["driver_id"],
			"event":         item["event"],
			"driver_status": item["driver_status"],
			"image_url":     item["image_url"],
			"thumbnail_url": item["thumbnail_url"],
			"created_at":    item["created_at"],
			"captured_at":   item["captured_at"],
			"speed":         item["speed"],
			"is_gif":        item["is_gif"],
			"frame_count":   item["frame_count"],
			"vehicle_name":  item["vehicle_name"],
			"plate_number":  item["plate_number"],
			"latitude":      item["latitude"],
			"longitude":     item["longitude"],
		})
	}
	if data == nil {
		data = []map[string]interface{}{}
	}
	Success(c, data)
}

// ApsFeedDateSummary returns counts per date.
func (h *DashboardHandler) ApsFeedDateSummary(c *gin.Context) {
	ownerID := h.ownerFromQueryOrUser(c)
	where := "1=1"
	args := []interface{}{}
	if ownerID != nil {
		where += " AND owner_id = ?"
		args = append(args, *ownerID)
	}
	if start := c.Query("start_date"); start != "" {
		where += " AND substr(created_at, 1, 10) >= ?"
		args = append(args, start)
	}
	if end := c.Query("end_date"); end != "" {
		where += " AND substr(created_at, 1, 10) <= ?"
		args = append(args, end)
	}

	rows, err := h.DB.Query(`
		SELECT substr(created_at, 1, 10) AS day, COUNT(*)
		FROM aps_events
		WHERE `+where+`
		GROUP BY day
		ORDER BY day DESC`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed")
		return
	}
	defer rows.Close()

	data := []map[string]interface{}{}
	for rows.Next() {
		var date string
		var count int
		_ = rows.Scan(&date, &count)
		data = append(data, map[string]interface{}{"date": date, "count": count})
	}
	Success(c, data)
}

// ApsAlerts vehicle or global alerts.
func (h *DashboardHandler) ApsAlerts(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{
		"total_events": 0, "fatigue_events": 0, "sleep_events": 0,
		"overspeed_events": 0, "distraction_events": 0, "no_face_events": 0,
	})
}

// ApsStats returns APS analytics for the selected date range and optional vehicle.
func (h *DashboardHandler) ApsStats(c *gin.Context) {
	where := "1=1"
	args := []interface{}{}
	ownerID := h.ownerFromQueryOrUser(c)
	if ownerID != nil {
		where += " AND owner_id = ?"
		args = append(args, *ownerID)
	}
	if vehicleID := c.Query("vehicle_id"); vehicleID != "" {
		where += " AND vehicle_id = ?"
		args = append(args, vehicleID)
	}
	where, args = applyDateFilter(where, args, "created_at", c)

	counts := eventCounts(h.DB, where, args)
	speed := h.speedStatsForAPS(c)
	risk := []gin.H{
		{"timeframe": "Morning", "value": counts["fatigue"], "percentage": percentage(counts["fatigue"], counts["total"]), "risk_level": riskLevel(counts["fatigue"])},
		{"timeframe": "Afternoon", "value": counts["overspeed"], "percentage": percentage(counts["overspeed"], counts["total"]), "risk_level": riskLevel(counts["overspeed"])},
		{"timeframe": "Night", "value": counts["sleep"] + counts["no_face"], "percentage": percentage(counts["sleep"]+counts["no_face"], counts["total"]), "risk_level": riskLevel(counts["sleep"] + counts["no_face"])},
	}
	critical := []gin.H{
		{"timeframe": "Fatigue", "count": counts["fatigue"], "fatigue": counts["fatigue"], "overspeed": 0, "no_face": 0, "sleep": 0, "distraction": 0},
		{"timeframe": "Overspeed", "count": counts["overspeed"], "fatigue": 0, "overspeed": counts["overspeed"], "no_face": 0, "sleep": 0, "distraction": 0},
		{"timeframe": "Sleep", "count": counts["sleep"], "fatigue": 0, "overspeed": 0, "no_face": 0, "sleep": counts["sleep"], "distraction": 0},
		{"timeframe": "No Face", "count": counts["no_face"], "fatigue": 0, "overspeed": 0, "no_face": counts["no_face"], "sleep": 0, "distraction": 0},
	}

	var vehicleName string
	var vehicleID interface{}
	if vid := c.Query("vehicle_id"); vid != "" {
		vehicleID = vid
		_ = h.DB.QueryRow(`SELECT vehicle_name FROM vehicles WHERE id = ?`, vid).Scan(&vehicleName)
	}

	c.JSON(http.StatusOK, gin.H{
		"alerts": gin.H{
			"total_alerts":       counts["total"],
			"fatigue_events":     counts["fatigue"],
			"overspeed_events":   counts["overspeed"],
			"distraction_events": counts["distraction"],
			"sleep_events":       counts["sleep"],
			"no_face_events":     counts["no_face"],
		},
		"risk_analysis":         risk,
		"speed_analysis":        speed,
		"critical_events_chart": critical,
		"aps_score": gin.H{
			"overall_score":       apsScore(counts["total"]),
			"sleeping_rating":     apsScore(counts["sleep"]),
			"yawning_rating":      apsScore(counts["fatigue"]),
			"rash_driving_rating": apsScore(counts["distraction"]),
			"overspeeding_rating": apsScore(counts["overspeed"]),
			"daily_breakdown":     []interface{}{},
		},
		"vehicle_id":   vehicleID,
		"vehicle_name": vehicleName,
	})
}

func (h *DashboardHandler) speedStatsForAPS(c *gin.Context) gin.H {
	where := "1=1"
	args := []interface{}{}
	if vehicleID := c.Query("vehicle_id"); vehicleID != "" {
		where += " AND vehicle_id = ?"
		args = append(args, vehicleID)
	}
	where, args = applyDateFilter(where, args, "created_at", c)
	var avg, high, low, current, accelAvg, accelHigh, accelLow float64
	_ = h.DB.QueryRow(`
		SELECT COALESCE(AVG(speed),0), COALESCE(MAX(speed),0), COALESCE(MIN(speed),0),
		       COALESCE(MAX(id),0), COALESCE(AVG(acceleration),0),
		       COALESCE(MAX(acceleration),0), COALESCE(MIN(acceleration),0)
		FROM live_vehicle_data WHERE `+where, args...).Scan(&avg, &high, &low, new(int), &accelAvg, &accelHigh, &accelLow)
	_ = h.DB.QueryRow(`SELECT COALESCE(speed,0) FROM live_vehicle_data WHERE `+where+` ORDER BY id DESC LIMIT 1`, args...).Scan(&current)
	return gin.H{
		"speed_data":     []interface{}{},
		"current_avg":    avg,
		"highest_avg":    high,
		"lowest_avg":     low,
		"current_change": 0,
		"highest_change": 0,
		"lowest_change":  0,
		"current_speed":  current,
		"accel_avg":      accelAvg,
		"accel_highest":  accelHigh,
		"accel_lowest":   accelLow,
	}
}

func percentage(value, total int) int {
	if total <= 0 {
		return 0
	}
	return int(float64(value) / float64(total) * 100)
}

func riskLevel(value int) string {
	if value >= 5 {
		return "high"
	}
	return "low"
}

func apsScore(events int) float64 {
	if events <= 0 {
		return 5
	}
	if events >= 25 {
		return 0
	}
	return 5 - float64(events)/5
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
