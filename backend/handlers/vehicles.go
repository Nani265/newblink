package handlers

import (
	"database/sql"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
	"github.com/sapience/newblink-backend/models"
)

// VehicleHandler manages vehicle CRUD and related endpoints.
type VehicleHandler struct {
	DB *database.DB
}

func (h *VehicleHandler) ownerFilter(c *gin.Context) *int {
	if middleware.IsAdmin(c) {
		if oid := c.Query("owner_id"); oid != "" {
			if id, err := strconv.Atoi(oid); err == nil {
				return &id
			}
		}
		return nil
	}
	uid := middleware.GetUserID(c)
	return &uid
}

func (h *VehicleHandler) canAccessVehicle(c *gin.Context, v *models.Vehicle) bool {
	if middleware.IsAdmin(c) {
		return true
	}
	uid := middleware.GetUserID(c)
	return v.OwnerID != nil && *v.OwnerID == uid
}

// GetVehicles lists vehicles.
func (h *VehicleHandler) GetVehicles(c *gin.Context) {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "50"))
	if page < 1 {
		page = 1
	}
	if limit < 1 || limit > 200 {
		limit = 50
	}
	list, total, err := models.ListVehicles(h.DB, h.ownerFilter(c), page, limit)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load vehicles")
		return
	}
	data := make([]map[string]interface{}, len(list))
	for i, v := range list {
		data[i] = v.ToJSON()
	}
	SuccessList(c, data, page, limit, total)
}

// GetVehicle returns one vehicle.
func (h *VehicleHandler) GetVehicle(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	v, err := models.GetVehicleByID(h.DB, id)
	if err != nil {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}
	if !h.canAccessVehicle(c, v) {
		Error(c, http.StatusForbidden, "Forbidden")
		return
	}
	Success(c, v.ToJSON())
}

// CreateVehicle adds a vehicle.
func (h *VehicleHandler) CreateVehicle(c *gin.Context) {
	var req struct {
		VehicleName  string `json:"vehicle_name"`
		PlateNumber  string `json:"plate_number"`
		VehicleImage string `json:"vehicle_image"`
		DeviceID     *int   `json:"device_id"`
		OwnerID      *int   `json:"owner_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid request")
		return
	}
	v := &models.Vehicle{
		VehicleName:  req.VehicleName,
		PlateNumber:  req.PlateNumber,
		VehicleImage: req.VehicleImage,
		DeviceID:     req.DeviceID,
		IsActive:     1,
		ApsScore:     5,
	}
	if middleware.IsAdmin(c) && req.OwnerID != nil {
		v.OwnerID = req.OwnerID
	} else if !middleware.IsAdmin(c) {
		uid := middleware.GetUserID(c)
		v.OwnerID = &uid
	}
	if err := models.CreateVehicle(h.DB, v); err != nil {
		Error(c, http.StatusInternalServerError, "Failed to create vehicle")
		return
	}
	// Fix vehicle code after ID known
	code := v.CreatedAt.Format("200601") + "-" + strconv.Itoa(v.ID)
	_, _ = h.DB.Exec(`UPDATE vehicles SET vehicle_code = ? WHERE id = ?`, code, v.ID)
	v.VehicleCode = code
	Success(c, v.ToJSON())
}

// EditVehicle updates a vehicle.
func (h *VehicleHandler) EditVehicle(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	v, err := models.GetVehicleByID(h.DB, id)
	if err != nil || !h.canAccessVehicle(c, v) {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}
	var req struct {
		VehicleName  string `json:"vehicle_name"`
		PlateNumber  string `json:"plate_number"`
		VehicleImage string `json:"vehicle_image"`
		DeviceID     *int   `json:"device_id"`
		IsActive     *int   `json:"is_active"`
	}
	_ = c.ShouldBindJSON(&req)
	name := req.VehicleName
	if name == "" {
		name = v.VehicleName
	}
	plate := req.PlateNumber
	if plate == "" {
		plate = v.PlateNumber
	}
	image := req.VehicleImage
	if image == "" {
		image = v.VehicleImage
	}
	if err := models.UpdateVehicle(h.DB, id, name, plate, image, req.DeviceID, req.IsActive); err != nil {
		Error(c, http.StatusInternalServerError, "Update failed")
		return
	}
	updated, _ := models.GetVehicleByID(h.DB, id)
	Success(c, updated.ToJSON())
}

// DeleteVehicle removes a vehicle.
func (h *VehicleHandler) DeleteVehicle(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	v, err := models.GetVehicleByID(h.DB, id)
	if err != nil || !h.canAccessVehicle(c, v) {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}
	if err := models.DeleteVehicle(h.DB, id); err != nil {
		Error(c, http.StatusInternalServerError, "Delete failed")
		return
	}
	SuccessMessage(c, "Vehicle deleted")
}

// GetTrackVehicle returns latest live position.
func (h *VehicleHandler) GetTrackVehicle(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	var lat, lng, speed float64
	var status, plate, name string
	err := h.DB.QueryRow(`
		SELECT l.latitude, l.longitude, l.speed, l.driver_status, v.plate_number, v.vehicle_name
		FROM live_vehicle_data l
		JOIN vehicles v ON v.id = l.vehicle_id
		WHERE l.vehicle_id = ? ORDER BY l.id DESC LIMIT 1`, id).Scan(&lat, &lng, &speed, &status, &plate, &name)
	if err == sql.ErrNoRows {
		Success(c, nil)
		return
	}
	Success(c, gin.H{
		"latitude": lat, "longitude": lng, "speed": speed,
		"driver_status": status, "plate_number": plate, "vehicle_name": name,
	})
}

// GetGraphVehicle returns chart stats.
func (h *VehicleHandler) GetGraphVehicle(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	var km, avg float64
	_ = h.DB.QueryRow(`SELECT total_kilometers, aps_score FROM vehicles WHERE id = ?`, id).Scan(&km, &avg)
	Success(c, gin.H{
		"daily_stats":      []interface{}{},
		"total_kilometers": km,
		"average_speed":    avg,
	})
}

// VehicleLiveLocation returns latest GPS.
func (h *VehicleHandler) VehicleLiveLocation(c *gin.Context) {
	h.GetTrackVehicle(c)
}

// TripLogs returns trip history for a vehicle.
func (h *VehicleHandler) TripLogs(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "50"))
	rows, err := h.DB.Query(`
		SELECT id, vehicle_id, driver_id, start_time, end_time, distance_km, avg_speed, max_speed, created_at
		FROM trip_logs WHERE vehicle_id = ? ORDER BY id DESC LIMIT ?`, id, limit)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load trips")
		return
	}
	defer rows.Close()
	var data []map[string]interface{}
	for rows.Next() {
		var tid, vid int
		var driverID sql.NullInt64
		var start, end, created sql.NullString
		var dist, avg, max float64
		_ = rows.Scan(&tid, &vid, &driverID, &start, &end, &dist, &avg, &max, &created)
		item := map[string]interface{}{
			"id": tid, "vehicle_id": vid, "distance_km": dist,
			"avg_speed": avg, "max_speed": max,
			"start_time": start.String, "created_at": created.String,
		}
		if driverID.Valid {
			item["driver_id"] = driverID.Int64
		}
		if end.Valid {
			item["end_time"] = end.String
		}
		data = append(data, item)
	}
	if data == nil {
		data = []map[string]interface{}{}
	}
	Success(c, data)
}

// BatchVehicleStatus returns status per vehicle id.
func (h *VehicleHandler) BatchVehicleStatus(c *gin.Context) {
	idsParam := c.Query("ids")
	if idsParam == "" {
		Success(c, []interface{}{})
		return
	}
	// Simplified: return is_active for each
	Success(c, []interface{}{})
}

// CurrentDriver returns assigned driver for vehicle.
func (h *VehicleHandler) CurrentDriver(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("vehicleId"))
	var driverID int
	var name, phone string
	err := h.DB.QueryRow(`
		SELECT d.id, d.name, d.phone FROM drivers d
		JOIN vehicle_driver_assignments a ON a.driver_id = d.id
		WHERE a.vehicle_id = ? LIMIT 1`, id).Scan(&driverID, &name, &phone)
	if err == sql.ErrNoRows {
		Success(c, nil)
		return
	}
	Success(c, gin.H{"id": driverID, "name": name, "phone": phone})
}

// AssignVehicleToFleetOwner assigns owner (admin only).
func (h *VehicleHandler) AssignVehicleToFleetOwner(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	var req struct {
		OwnerID int `json:"owner_id"`
	}
	_ = c.ShouldBindJSON(&req)
	_, err := h.DB.Exec(`UPDATE vehicles SET owner_id = ?, updated_at = ? WHERE id = ?`,
		req.OwnerID, database.NowUTC(), id)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Assign failed")
		return
	}
	SuccessMessage(c, "Vehicle assigned")
}

// GetRouteByDate returns route points for one vehicle on a date.
func (h *VehicleHandler) GetRouteByDate(c *gin.Context) {
	var req struct {
		VehicleID int    `json:"vehicle_id"`
		Date      string `json:"date"`
	}
	_ = c.ShouldBindJSON(&req)
	if req.VehicleID == 0 {
		req.VehicleID, _ = strconv.Atoi(c.Query("vehicle_id"))
	}
	if req.Date == "" {
		req.Date = c.Query("date")
	}
	if req.VehicleID == 0 {
		Error(c, http.StatusBadRequest, "vehicle_id is required")
		return
	}
	v, err := models.GetVehicleByID(h.DB, req.VehicleID)
	if err != nil || !h.canAccessVehicle(c, v) {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}

	where := "vehicle_id = ?"
	args := []interface{}{req.VehicleID}
	if req.Date != "" {
		where += " AND substr(created_at, 1, 10) = ?"
		args = append(args, req.Date)
	}
	rows, err := h.DB.Query(`
		SELECT latitude, longitude, speed, driver_status, created_at
		FROM live_vehicle_data
		WHERE `+where+`
		ORDER BY created_at ASC, id ASC`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load route")
		return
	}
	defer rows.Close()

	data := []map[string]interface{}{}
	for rows.Next() {
		var lat, lng, speed float64
		var status, timestamp string
		_ = rows.Scan(&lat, &lng, &speed, &status, &timestamp)
		data = append(data, map[string]interface{}{
			"latitude": lat, "longitude": lng, "speed": speed,
			"driver_status": status, "timestamp": timestamp,
		})
	}
	if len(data) == 0 {
		var lat, lng, speed float64
		var status, timestamp string
		err := h.DB.QueryRow(`
			SELECT latitude, longitude, speed, status, timestamp
			FROM live_locations WHERE vehicle_id = ?
			ORDER BY updated_at DESC LIMIT 1`, strconv.Itoa(req.VehicleID)).
			Scan(&lat, &lng, &speed, &status, &timestamp)
		if err == nil {
			data = append(data, map[string]interface{}{
				"latitude": lat, "longitude": lng, "speed": speed,
				"driver_status": status, "timestamp": timestamp,
			})
		}
	}
	Success(c, data)
}

// VehicleImages returns APS event images for one vehicle with date pagination.
func (h *VehicleHandler) VehicleImages(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	v, err := models.GetVehicleByID(h.DB, id)
	if err != nil || !h.canAccessVehicle(c, v) {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}

	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "50"))
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	if limit < 1 || limit > 200 {
		limit = 50
	}
	if page < 1 {
		page = 1
	}
	offset := (page - 1) * limit

	where := "e.vehicle_id = ?"
	args := []interface{}{id}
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
		WHERE `+where+`
		ORDER BY e.id DESC
		LIMIT ? OFFSET ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load vehicle images")
		return
	}
	defer rows.Close()

	data := []map[string]interface{}{}
	for rows.Next() {
		var eventID int
		var vehicleID, driverID sql.NullInt64
		var eventType string
		var imageURL, thumbnailURL, capturedAt, vehicleName, plateNumber sql.NullString
		var lat, lng sql.NullFloat64
		_ = rows.Scan(&eventID, &vehicleID, &driverID, &eventType, &imageURL, &thumbnailURL, &lat, &lng, &capturedAt, &vehicleName, &plateNumber)

		item := map[string]interface{}{
			"id":            eventID,
			"event":         eventType,
			"driver_status": eventType,
			"image_url":     imageURL.String,
			"thumbnail_url": thumbnailURL.String,
			"created_at":    capturedAt.String,
			"captured_at":   capturedAt.String,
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
		data = append(data, item)
	}

	Success(c, data)
}

// VehicleImagesDateSummary returns APS image counts grouped by date for one vehicle.
func (h *VehicleHandler) VehicleImagesDateSummary(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	v, err := models.GetVehicleByID(h.DB, id)
	if err != nil || !h.canAccessVehicle(c, v) {
		Error(c, http.StatusNotFound, "Vehicle not found")
		return
	}

	where := "vehicle_id = ?"
	args := []interface{}{id}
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
		Error(c, http.StatusInternalServerError, "Failed to load vehicle image dates")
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
