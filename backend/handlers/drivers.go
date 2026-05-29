package handlers

import (
	"net/http"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
	"github.com/sapience/newblink-backend/models"
)

// DriverHandler manages driver CRUD.
type DriverHandler struct {
	DB *database.DB
}

func (h *DriverHandler) ownerFilter(c *gin.Context) *int {
	if middleware.IsAdmin(c) {
		return nil
	}
	uid := middleware.GetUserID(c)
	return &uid
}

func (h *DriverHandler) canAccess(c *gin.Context, d *models.Driver) bool {
	if middleware.IsAdmin(c) {
		return true
	}
	uid := middleware.GetUserID(c)
	return d.OwnerID != nil && *d.OwnerID == uid
}

// GetDrivers lists drivers.
func (h *DriverHandler) GetDrivers(c *gin.Context) {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "50"))
	list, total, err := models.ListDrivers(h.DB, h.ownerFilter(c), page, limit)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load drivers")
		return
	}
	data := make([]map[string]interface{}, len(list))
	for i, d := range list {
		data[i] = d.ToJSON()
	}
	SuccessList(c, data, page, limit, total)
}

// GetDriverDetail returns driver detail.
func (h *DriverHandler) GetDriverDetail(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	d, err := models.GetDriverByID(h.DB, id)
	if err != nil || !h.canAccess(c, d) {
		Error(c, http.StatusNotFound, "Driver not found")
		return
	}
	Success(c, d.ToJSON())
}

// CreateDriver creates a driver.
func (h *DriverHandler) CreateDriver(c *gin.Context) {
	var req struct {
		Name          string  `json:"name"`
		Phone         string  `json:"phone"`
		LicenceNumber *string `json:"licence_number"`
		Image         *string `json:"image"`
		OwnerID       *int    `json:"owner_id"`
	}
	_ = c.ShouldBindJSON(&req)
	d := &models.Driver{Name: req.Name, Phone: req.Phone, LicenceNumber: req.LicenceNumber, Image: req.Image, Status: 1}
	if middleware.IsAdmin(c) && req.OwnerID != nil {
		d.OwnerID = req.OwnerID
	} else {
		uid := middleware.GetUserID(c)
		d.OwnerID = &uid
	}
	if err := models.CreateDriver(h.DB, d); err != nil {
		Error(c, http.StatusInternalServerError, "Failed to create driver")
		return
	}
	Success(c, d.ToJSON())
}

// EditDriver updates driver.
func (h *DriverHandler) EditDriver(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	d, err := models.GetDriverByID(h.DB, id)
	if err != nil || !h.canAccess(c, d) {
		Error(c, http.StatusNotFound, "Driver not found")
		return
	}
	var req struct {
		Name          string  `json:"name"`
		Phone         string  `json:"phone"`
		LicenceNumber *string `json:"licence_number"`
		Image         *string `json:"image"`
	}
	_ = c.ShouldBindJSON(&req)
	name := req.Name
	if name == "" {
		name = d.Name
	}
	phone := req.Phone
	if phone == "" {
		phone = d.Phone
	}
	_ = models.UpdateDriver(h.DB, id, name, phone, req.LicenceNumber, req.Image)
	updated, _ := models.GetDriverByID(h.DB, id)
	Success(c, updated.ToJSON())
}

// DeleteDriver deletes driver.
func (h *DriverHandler) DeleteDriver(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	d, err := models.GetDriverByID(h.DB, id)
	if err != nil || !h.canAccess(c, d) {
		Error(c, http.StatusNotFound, "Driver not found")
		return
	}
	_ = models.DeleteDriver(h.DB, id)
	SuccessMessage(c, "Driver deleted")
}

// TransferDriver changes owner.
func (h *DriverHandler) TransferDriver(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	var req struct {
		OwnerID int `json:"owner_id"`
	}
	_ = c.ShouldBindJSON(&req)
	_, _ = h.DB.Exec(`UPDATE drivers SET owner_id = ?, updated_at = ? WHERE id = ?`,
		req.OwnerID, database.NowUTC(), id)
	SuccessMessage(c, "Driver transferred")
}

// DriverPerformance returns performance metrics.
func (h *DriverHandler) DriverPerformance(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	counts := eventCounts(h.DB, "driver_id = ?", []interface{}{driverID})
	score := apsScore(counts["total"])
	Success(c, gin.H{
		"aps_score": score,
		"events": gin.H{
			"total": counts["total"], "fatigue": counts["fatigue"],
			"sleep": counts["sleep"], "overspeed": counts["overspeed"],
			"distraction": counts["distraction"], "no_face": counts["no_face"],
		},
	})
}

// DriverLiveStatus returns live status.
func (h *DriverHandler) DriverLiveStatus(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	var status string
	err := h.DB.QueryRow(`SELECT event_type FROM aps_events WHERE driver_id = ? ORDER BY id DESC LIMIT 1`, id).Scan(&status)
	if err != nil {
		status = "Idle"
	}
	Success(c, gin.H{"driver_id": id, "driver_status": firstNonEmpty(status, "Idle")})
}

// BatchDriverStatus returns statuses for ids query param.
func (h *DriverHandler) BatchDriverStatus(c *gin.Context) {
	ids := strings.Split(c.Query("ids"), ",")
	data := []map[string]interface{}{}
	for _, raw := range ids {
		id, err := strconv.Atoi(strings.TrimSpace(raw))
		if err != nil || id == 0 {
			continue
		}
		var status string
		_ = h.DB.QueryRow(`SELECT event_type FROM aps_events WHERE driver_id = ? ORDER BY id DESC LIMIT 1`, id).Scan(&status)
		data = append(data, map[string]interface{}{"driver_id": id, "driver_status": firstNonEmpty(status, "Idle")})
	}
	Success(c, data)
}

// DriverFeed returns APS images for driver.
func (h *DriverHandler) DriverFeed(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	limit := queryInt(c, "limit", 50)
	if limit < 1 || limit > 200 {
		limit = 50
	}
	where := "driver_id = ?"
	args := []interface{}{driverID}
	where, args = applyDateFilter(where, args, "created_at", c)
	args = append(args, limit)
	rows, err := h.DB.Query(`
		SELECT id, image_url, thumbnail_url, event_type, created_at,
		       COALESCE(latitude,0), COALESCE(longitude,0), COALESCE(vehicle_id,0)
		FROM aps_events WHERE `+where+` ORDER BY id DESC LIMIT ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load driver feed")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id, vehicleID int
		var imageURL, thumbURL, eventType, created string
		var lat, lng float64
		_ = rows.Scan(&id, &imageURL, &thumbURL, &eventType, &created, &lat, &lng, &vehicleID)
		data = append(data, map[string]interface{}{
			"id": id, "vehicle_id": vehicleID, "driver_id": driverID,
			"image_url": imageURL, "thumbnail_url": thumbURL,
			"driver_status": eventType, "event_type": eventType,
			"captured_at": created, "created_at": created,
			"latitude": lat, "longitude": lng,
		})
	}
	Success(c, data)
}

// DriverFeedDateSummary returns date counts.
func (h *DriverHandler) DriverFeedDateSummary(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	rows, err := h.DB.Query(`
		SELECT substr(created_at, 1, 10) AS day, COUNT(*)
		FROM aps_events
		WHERE driver_id = ?
		GROUP BY day ORDER BY day DESC`, driverID)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load date summary")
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

// RegisterFace stores face registration metadata for a driver.
func (h *DriverHandler) RegisterFace(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	faceID := "face_" + randomToken(8)
	now := database.NowUTC()
	_, err := h.DB.Exec(`
		UPDATE drivers
		SET face_id = ?, face_registered_at = ?, face_registration_status = 'registered', updated_at = ?
		WHERE id = ?`, faceID, now, now, driverID)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to register face")
		return
	}
	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "Face registered",
		"data": gin.H{
			"faceId": faceID,
			"s3Url":  "",
			"qualityScores": gin.H{
				"sharpness": 1, "brightness": 1, "confidence": 1,
			},
		},
	})
}

// DeleteFace clears face registration metadata.
func (h *DriverHandler) DeleteFace(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	_, _ = h.DB.Exec(`
		UPDATE drivers
		SET face_id = NULL, face_registered_at = NULL, face_s3_key = NULL, face_s3_url = NULL,
		    face_registration_status = 'pending', updated_at = ?
		WHERE id = ?`, database.NowUTC(), driverID)
	SuccessMessage(c, "Face removed")
}

// RecognitionLogs returns recognition-like APS events for one driver.
func (h *DriverHandler) RecognitionLogs(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	h.recognitionLogs(c, "driver_id = ?", []interface{}{driverID})
}

// GetAllDrivers for installation flow.
func (h *DriverHandler) GetAllDrivers(c *gin.Context) {
	h.GetDrivers(c)
}

// VehicleRecognitionLogs returns recognition-like APS events for one vehicle.
func (h *DriverHandler) VehicleRecognitionLogs(c *gin.Context) {
	vehicleID, _ := strconv.Atoi(c.Param("vehicleId"))
	h.recognitionLogs(c, "vehicle_id = ?", []interface{}{vehicleID})
}

// DriverApsAlerts returns APS counts for one driver and selected date range.
func (h *DriverHandler) DriverApsAlerts(c *gin.Context) {
	driverID, _ := strconv.Atoi(c.Param("id"))
	where := "driver_id = ?"
	args := []interface{}{driverID}
	where, args = applyDateFilter(where, args, "created_at", c)
	counts := eventCounts(h.DB, where, args)
	Success(c, gin.H{
		"total_events": counts["total"], "fatigue_events": counts["fatigue"], "sleep_events": counts["sleep"],
		"overspeed_events": counts["overspeed"], "distraction_events": counts["distraction"], "no_face_events": counts["no_face"],
	})
}

func (h *DriverHandler) recognitionLogs(c *gin.Context, where string, args []interface{}) {
	limit := queryInt(c, "limit", 20)
	if limit < 1 || limit > 100 {
		limit = 20
	}
	args = append(args, limit)
	rows, err := h.DB.Query(`
		SELECT id, COALESCE(vehicle_id,0), COALESCE(driver_id,0), event_type, created_at
		FROM aps_events
		WHERE `+where+`
		ORDER BY id DESC LIMIT ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load recognition logs")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id, vehicleID, driverID int
		var eventType, created string
		_ = rows.Scan(&id, &vehicleID, &driverID, &eventType, &created)
		isMatch := normalizeEventKey(eventType) != "no_face"
		data = append(data, map[string]interface{}{
			"id": id, "vehicle_id": vehicleID, "assigned_driver_id": driverID,
			"recognized_driver_id": driverID, "similarity": 0, "confidence": 0,
			"is_match": isMatch, "recognized_name": "", "status": eventType,
			"processing_time_ms": 0, "created_at": created,
		})
	}
	Success(c, data)
}
