package handlers

import (
	"database/sql"
	"fmt"
	"math"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
)

// ReportHandler serves trip lists, vehicle reports, and driver reports.
type ReportHandler struct {
	DB *database.DB
}

func (h *ReportHandler) Trips(c *gin.Context) {
	limit := queryInt(c, "limit", 50)
	if limit < 1 || limit > 200 {
		limit = 50
	}
	where := "1=1"
	args := []interface{}{}
	if !middleware.IsAdmin(c) {
		where += " AND v.owner_id = ?"
		args = append(args, middleware.GetUserID(c))
	}
	if vehicleID := c.Query("vehicle_id"); vehicleID != "" {
		where += " AND t.vehicle_id = ?"
		args = append(args, vehicleID)
	}
	where, args = applyDateFilter(where, args, "t.start_time", c)
	if search := strings.TrimSpace(c.Query("search")); search != "" {
		like := "%" + search + "%"
		where += " AND (v.vehicle_name LIKE ? OR v.plate_number LIKE ? OR v.vehicle_code LIKE ?)"
		args = append(args, like, like, like)
	}
	args = append(args, limit)

	rows, err := h.DB.Query(`
		SELECT t.id, t.vehicle_id, v.vehicle_name, v.plate_number, t.distance_km,
		       t.start_time, COALESCE(t.end_time, t.start_time),
		       COALESCE(t.start_lat, 0), COALESCE(t.start_lng, 0),
		       COALESCE(t.end_lat, 0), COALESCE(t.end_lng, 0)
		FROM trip_logs t
		JOIN vehicles v ON v.id = t.vehicle_id
		WHERE `+where+`
		ORDER BY t.start_time DESC LIMIT ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load trip logs")
		return
	}
	defer rows.Close()

	data := []map[string]interface{}{}
	for rows.Next() {
		var id, vehicleID int
		var vehicleName, plate, start, end string
		var distance, startLat, startLng, endLat, endLng float64
		_ = rows.Scan(&id, &vehicleID, &vehicleName, &plate, &distance, &start, &end, &startLat, &startLng, &endLat, &endLng)
		data = append(data, map[string]interface{}{
			"id": id, "trip_uid": fmt.Sprintf("TRIP-%06d", id), "vehicle_id": vehicleID,
			"vehicle_name": vehicleName, "plate_number": plate,
			"start_location": formatLocation(startLat, startLng), "end_location": formatLocation(endLat, endLng),
			"distance": distance, "duration": durationMinutes(start, end),
			"start_time": start, "end_time": end,
			"start_lat": startLat, "start_lng": startLng, "end_lat": endLat, "end_lng": endLng,
		})
	}
	Success(c, data)
}

func (h *ReportHandler) TripReport(c *gin.Context) {
	vehicleID, _ := strconv.Atoi(c.Param("id"))
	date := c.Query("date")
	h.vehicleTripReport(c, vehicleID, date)
}

func (h *ReportHandler) TripReportByDate(c *gin.Context) {
	var req struct {
		VehicleID int    `json:"vehicle_id"`
		Date      string `json:"date"`
	}
	_ = c.ShouldBindJSON(&req)
	h.vehicleTripReport(c, req.VehicleID, req.Date)
}

func (h *ReportHandler) DriverTripReport(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	h.driverTripReport(c, driverID, c.Query("date"))
}

func (h *ReportHandler) DriverTripReportByDate(c *gin.Context) {
	var req struct {
		DriverID int    `json:"driver_id"`
		Date     string `json:"date"`
	}
	_ = c.ShouldBindJSON(&req)
	h.driverTripReport(c, req.DriverID, req.Date)
}

func (h *ReportHandler) vehicleTripReport(c *gin.Context, vehicleID int, date string) {
	vehicle, err := h.vehicleDetails(vehicleID)
	if err != nil {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}
	if !middleware.IsAdmin(c) && intFromMap(vehicle, "owner_id") != middleware.GetUserID(c) {
		Error(c, http.StatusForbidden, "Forbidden")
		return
	}
	report := h.buildTripReportPayload(vehicleID, 0, date)
	report["vehicle_details"] = vehicle
	Success(c, report)
}

func (h *ReportHandler) driverTripReport(c *gin.Context, driverID int, date string) {
	driver := h.driverDetails(driverID)
	vehicleID := intFromMap(driver, "vehicle_id")
	if vehicleID == 0 {
		_ = h.DB.QueryRow(`SELECT vehicle_id FROM vehicle_driver_assignments WHERE driver_id = ? LIMIT 1`, driverID).Scan(&vehicleID)
	}
	vehicle, _ := h.vehicleDetails(vehicleID)
	report := h.buildTripReportPayload(vehicleID, driverID, date)
	report["driver_details"] = driver
	report["vehicle_details"] = vehicle
	Success(c, report)
}

func (h *ReportHandler) buildTripReportPayload(vehicleID, driverID int, date string) map[string]interface{} {
	speed := h.speedSummary(vehicleID, date)
	aps := h.apsSummary(vehicleID, driverID, date)
	trip := h.latestTripInfo(vehicleID, driverID, date)
	images := h.tripImages(vehicleID, driverID, date, 100)
	return map[string]interface{}{
		"speed_analysis": speed,
		"aps_events":     aps,
		"trip_info":      trip,
		"trip_images":    images,
	}
}

func (h *ReportHandler) vehicleDetails(vehicleID int) (map[string]interface{}, error) {
	var ownerID sql.NullInt64
	var name, plate, image string
	err := h.DB.QueryRow(`SELECT vehicle_name, plate_number, vehicle_image, owner_id FROM vehicles WHERE id = ?`, vehicleID).
		Scan(&name, &plate, &image, &ownerID)
	if err != nil {
		return nil, err
	}
	data := map[string]interface{}{
		"vehicle_id": vehicleID, "vehicle_name": name, "vehicle_number": plate, "vehicle_image": image,
		"departure": "N/A", "arrival": "N/A", "start_time": "N/A", "end_time": "N/A",
	}
	if ownerID.Valid {
		data["owner_id"] = int(ownerID.Int64)
	}
	return data, nil
}

func (h *ReportHandler) driverDetails(driverID int) map[string]interface{} {
	var name, phone, image, licence, licenceImage string
	var vehicleID sql.NullInt64
	_ = h.DB.QueryRow(`SELECT name, phone, image, licence_number, licence_image, vehicle_id FROM drivers WHERE id = ?`, driverID).
		Scan(&name, &phone, &image, &licence, &licenceImage, &vehicleID)
	data := map[string]interface{}{
		"driver_id": driverID, "driver_name": name, "driver_phone": phone,
		"driver_image": image, "licence_number": licence, "licence_image": licenceImage,
	}
	if vehicleID.Valid {
		data["vehicle_id"] = int(vehicleID.Int64)
	}
	return data
}

func (h *ReportHandler) speedSummary(vehicleID int, date string) map[string]interface{} {
	where := "vehicle_id = ?"
	args := []interface{}{vehicleID}
	if date != "" {
		where += " AND substr(created_at, 1, 10) = ?"
		args = append(args, date)
	}
	var maxSpeed, minSpeed, avgSpeed float64
	_ = h.DB.QueryRow(`SELECT COALESCE(MAX(speed),0), COALESCE(MIN(speed),0), COALESCE(AVG(speed),0) FROM live_vehicle_data WHERE `+where, args...).
		Scan(&maxSpeed, &minSpeed, &avgSpeed)
	return map[string]interface{}{
		"top_speed": maxSpeed, "lowest_speed": minSpeed, "average_speed": avgSpeed,
		"top_speed_change": 0, "lowest_speed_change": 0,
		"previous_top_speed": 0, "previous_lowest_speed": 0,
	}
}

func (h *ReportHandler) apsSummary(vehicleID, driverID int, date string) map[string]interface{} {
	where := "1=1"
	args := []interface{}{}
	if vehicleID > 0 {
		where += " AND vehicle_id = ?"
		args = append(args, vehicleID)
	}
	if driverID > 0 {
		where += " AND driver_id = ?"
		args = append(args, driverID)
	}
	if date != "" {
		where += " AND substr(created_at, 1, 10) = ?"
		args = append(args, date)
	}
	counts := eventCounts(h.DB, where, args)
	return map[string]interface{}{
		"total_events": counts["total"], "fatigue_events": counts["fatigue"],
		"sleep_events": counts["sleep"], "overspeed_events": counts["overspeed"],
		"no_face_events": counts["no_face"],
	}
}

func (h *ReportHandler) latestTripInfo(vehicleID, driverID int, date string) map[string]interface{} {
	where := "vehicle_id = ?"
	args := []interface{}{vehicleID}
	if driverID > 0 {
		where += " AND driver_id = ?"
		args = append(args, driverID)
	}
	if date != "" {
		where += " AND substr(start_time, 1, 10) = ?"
		args = append(args, date)
	}
	var id, duration int
	var distance float64
	var start, end string
	var startLat, startLng, endLat, endLng sql.NullFloat64
	err := h.DB.QueryRow(`
		SELECT id, distance_km, CAST((julianday(COALESCE(end_time, start_time)) - julianday(start_time)) * 24 * 60 AS INTEGER),
		       start_time, COALESCE(end_time, start_time), start_lat, start_lng, end_lat, end_lng
		FROM trip_logs WHERE `+where+` ORDER BY start_time DESC LIMIT 1`, args...).
		Scan(&id, &distance, &duration, &start, &end, &startLat, &startLng, &endLat, &endLng)
	if err != nil {
		return map[string]interface{}{"trip_id": 0}
	}
	return map[string]interface{}{
		"trip_id": id, "distance": distance, "duration": duration,
		"start_time": start, "end_time": end,
		"start_location": formatLocation(startLat.Float64, startLng.Float64),
		"end_location":   formatLocation(endLat.Float64, endLng.Float64),
	}
}

func (h *ReportHandler) tripImages(vehicleID, driverID int, date string, limit int) []map[string]interface{} {
	where := "1=1"
	args := []interface{}{}
	if vehicleID > 0 {
		where += " AND vehicle_id = ?"
		args = append(args, vehicleID)
	}
	if driverID > 0 {
		where += " AND driver_id = ?"
		args = append(args, driverID)
	}
	if date != "" {
		where += " AND substr(created_at, 1, 10) = ?"
		args = append(args, date)
	}
	args = append(args, limit)
	rows, err := h.DB.Query(`
		SELECT id, image_url, thumbnail_url, event_type, created_at,
		       COALESCE(latitude,0), COALESCE(longitude,0)
		FROM aps_events WHERE `+where+` ORDER BY id DESC LIMIT ?`, args...)
	if err != nil {
		return []map[string]interface{}{}
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id int
		var img, thumb, status, captured string
		var lat, lng float64
		_ = rows.Scan(&id, &img, &thumb, &status, &captured, &lat, &lng)
		data = append(data, map[string]interface{}{
			"id": id, "image_url": img, "thumbnail_url": thumb,
			"driver_status": status, "captured_at": captured,
			"latitude": lat, "longitude": lng,
		})
	}
	return data
}

func applyDateFilter(where string, args []interface{}, column string, c *gin.Context) (string, []interface{}) {
	if start, end := c.Query("start_date"), c.Query("end_date"); start != "" && end != "" {
		return where + " AND substr(" + column + ", 1, 10) BETWEEN ? AND ?", append(args, start, end)
	}
	switch c.DefaultQuery("date", "") {
	case "today":
		return where + " AND substr(" + column + ", 1, 10) = ?", append(args, time.Now().UTC().Format("2006-01-02"))
	case "week":
		return where + " AND " + column + " >= ?", append(args, time.Now().UTC().AddDate(0, 0, -7).Format(time.RFC3339))
	case "month":
		return where + " AND " + column + " >= ?", append(args, time.Now().UTC().AddDate(0, -1, 0).Format(time.RFC3339))
	default:
		return where, args
	}
}

func eventCounts(db *database.DB, where string, args []interface{}) map[string]int {
	rows, err := db.Query(`SELECT event_type, COUNT(*) FROM aps_events WHERE `+where+` GROUP BY event_type`, args...)
	counts := map[string]int{"total": 0, "fatigue": 0, "sleep": 0, "overspeed": 0, "distraction": 0, "no_face": 0}
	if err != nil {
		return counts
	}
	defer rows.Close()
	for rows.Next() {
		var event string
		var count int
		_ = rows.Scan(&event, &count)
		counts["total"] += count
		key := normalizeEventKey(event)
		counts[key] += count
	}
	return counts
}

func normalizeEventKey(event string) string {
	switch strings.ToLower(event) {
	case "sleeping", "sleep", "looking_down":
		return "sleep"
	case "yawning", "fatigue", "drowsy":
		return "fatigue"
	case "overspeeding", "overspeed", "extremeoverspeeding":
		return "overspeed"
	case "noface", "no_face":
		return "no_face"
	case "distraction", "rashdriving":
		return "distraction"
	default:
		return "fatigue"
	}
}

func durationMinutes(start, end string) int {
	a, errA := time.Parse(time.RFC3339, start)
	b, errB := time.Parse(time.RFC3339, end)
	if errA != nil || errB != nil {
		return 0
	}
	return int(math.Max(0, b.Sub(a).Minutes()))
}

func formatLocation(lat, lng float64) string {
	if lat == 0 && lng == 0 {
		return "N/A"
	}
	return fmt.Sprintf("%.5f, %.5f", lat, lng)
}

func intFromMap(m map[string]interface{}, key string) int {
	switch v := m[key].(type) {
	case int:
		return v
	case int64:
		return int(v)
	case float64:
		return int(v)
	default:
		return 0
	}
}
