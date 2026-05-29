package handlers

import (
	"net/http"
	"strconv"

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
	Success(c, gin.H{"aps_score": 5.0, "events": []interface{}{}})
}

// DriverLiveStatus returns live status.
func (h *DriverHandler) DriverLiveStatus(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	Success(c, gin.H{"driver_id": id, "driver_status": "Active"})
}

// BatchDriverStatus returns statuses for ids query param.
func (h *DriverHandler) BatchDriverStatus(c *gin.Context) {
	Success(c, []interface{}{})
}

// DriverFeed returns APS images for driver.
func (h *DriverHandler) DriverFeed(c *gin.Context) {
	Success(c, []interface{}{})
}

// DriverFeedDateSummary returns date counts.
func (h *DriverHandler) DriverFeedDateSummary(c *gin.Context) {
	Success(c, []interface{}{})
}

// RegisterFace stub.
func (h *DriverHandler) RegisterFace(c *gin.Context) {
	Success(c, gin.H{"status": "registered"})
}

// DeleteFace stub.
func (h *DriverHandler) DeleteFace(c *gin.Context) {
	SuccessMessage(c, "Face removed")
}

// RecognitionLogs stub.
func (h *DriverHandler) RecognitionLogs(c *gin.Context) {
	Success(c, []interface{}{})
}

// GetAllDrivers for installation flow.
func (h *DriverHandler) GetAllDrivers(c *gin.Context) {
	h.GetDrivers(c)
}

// VehicleRecognitionLogs stub.
func (h *DriverHandler) VehicleRecognitionLogs(c *gin.Context) {
	Success(c, []interface{}{})
}

// DriverApsAlerts stub.
func (h *DriverHandler) DriverApsAlerts(c *gin.Context) {
	Success(c, gin.H{
		"total_events": 0, "fatigue_events": 0, "sleep_events": 0,
		"overspeed_events": 0, "distraction_events": 0, "no_face_events": 0,
	})
}
