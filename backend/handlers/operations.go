package handlers

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
	"golang.org/x/crypto/bcrypt"
)

// OperationsHandler provides persisted baseline APIs for admin operation pages.
type OperationsHandler struct {
	DB *database.DB
}

func (h *OperationsHandler) Register(r *gin.RouterGroup) {
	r.GET("/team-members", h.TeamMembers)
	r.POST("/team-members", h.CreateTeamMember)
	r.PUT("/team-members/:id", h.UpdateTeamMember)
	r.DELETE("/team-members/:id", h.DeleteTeamMember)
	r.POST("/team-members/:id/reset-password", h.ResetTeamPassword)

	r.GET("/inventory/stats", h.InventoryStats)
	r.GET("/inventory", h.ListKind("inventory"))
	r.GET("/inventory/by-manufacturing/:id", h.ListKind("inventory"))
	r.GET("/manufacturing/batches", h.ListKind("manufacturing_batch"))
	r.GET("/manufacturing/batch-barcodes/:id", h.BatchBarcodes)
	r.POST("/manufacturing/batch", h.CreateKind("manufacturing_batch"))
	r.GET("/get-manufacturers", h.Manufacturers)
	r.GET("/search-unlinked-devices", h.SearchUnlinkedDevices)
	r.POST("/manufacturing/link-device", h.CreateKind("device_link"))
	r.POST("/manufacturing/final-qc", h.CreateKind("final_qc"))

	r.GET("/installation/dashboard", h.InstallationDashboard)
	r.GET("/installation", h.ListKind("installation"))
	r.PATCH("/installation/:id", h.UpdateKind("installation"))
	r.PUT("/installation/:id", h.UpdateKind("installation"))
	r.PATCH("/installation/:id/status", h.UpdateRecordStatus("installation"))
	r.PUT("/installation/:id/schedule", h.UpdateInstallationSchedule)
	r.GET("/installation/installed-vehicles", h.InstalledVehicles)
	r.GET("/installation/assignable-devices", h.SearchUnlinkedDevices)
	r.GET("/installation/search-fleet-owners", h.FleetOwnersSearch)
	r.POST("/installation/assign-device", h.AssignInstallationDevice)
	r.POST("/installation/create-vehicle", h.CreateInstallationVehicle)
	r.GET("/installation/installers", h.Installers)
	r.GET("/installation/verify-data/:id", h.VerifyInstallationData)

	r.GET("/orders/stats", h.OrderStats)
	r.GET("/orders/pending", h.ListKindWithStatus("order", "pending"))
	r.GET("/orders", h.ListKind("order"))
	r.POST("/orders", h.CreateKind("order"))
	r.PUT("/orders/:id", h.UpdateKind("order"))
	r.PATCH("/orders/:id", h.UpdateKind("order"))
	r.PUT("/orders/:id/status", h.UpdateRecordStatus("order"))
	r.PATCH("/orders/:id/status", h.UpdateRecordStatus("order"))
	r.GET("/leads", h.ListKind("lead"))
	r.POST("/leads", h.CreateKind("lead"))
	r.PUT("/leads/:id", h.UpdateKind("lead"))
	r.PATCH("/leads/:id", h.UpdateKind("lead"))
	r.PATCH("/leads/:id/status", h.UpdateRecordStatus("lead"))
	r.PUT("/leads/:id/status", h.UpdateRecordStatus("lead"))

	r.GET("/pi-control/devices", h.PiDevices)
	r.GET("/pi-control/devices/:id/status", h.PiDeviceStatus)
	r.POST("/pi-control/devices/:id/command", h.PiCommand)
	r.GET("/pi-control/mqtt-status", func(c *gin.Context) { Success(c, gin.H{"connected": false}) })
	r.GET("/pi-control/devices/:id/response", h.PiResponse)
	r.GET("/pi-control/devices/:id/history", h.ListKind("pi_command"))
	r.GET("/pi-control/devices/:id/metrics", h.PiMetrics)

	r.GET("/ota/files", h.ListKind("ota_file"))
	r.GET("/ota/files/:id", h.GetKind("ota_file"))
	r.GET("/ota/files/:id/download", h.OTADownload)
	r.POST("/ota/upload", h.OTAUpload)
	r.DELETE("/ota/files/:id", h.DeleteKind("ota_file"))
	r.GET("/ota/stats", h.OTAStats)
	r.POST("/ota/deploy", h.OTADeploy)
	r.POST("/ota/bulk-deploy", h.OTADeploy)
	r.GET("/ota/deployments", h.ListKind("ota_deployment"))
	r.GET("/ota/all-deployments", h.ListKind("ota_deployment"))
	r.GET("/ota/devices/:id/version", h.DeviceVersion)
	r.GET("/ota/versions", h.DeviceVersions)
	r.GET("/auth/ota/check-updates", h.CheckUpdates)
	r.POST("/ota/deployments/:id/cancel", h.UpdateKindStatus("ota_deployment", "cancelled"))
	r.POST("/ota/deployments/:id/retry", h.UpdateKindStatus("ota_deployment", "pending"))
	r.POST("/ota/deployments/:id/rollback", h.UpdateKindStatus("ota_deployment", "rollback_requested"))
	r.GET("/ota/bundles/latest", h.LatestBundle)

	r.POST("/barcode/validate", h.BarcodeValidate)
	r.POST("/barcode/generate", h.BarcodeGenerate)
	r.POST("/barcode/scan", h.CreateKind("barcode_scan"))
	r.GET("/system/barcode-key", h.BarcodeKey)
	r.GET("/face-recognition/alerts", h.FaceRecognitionAlerts)
	r.GET("/face-recognition/alerts/unread-count", h.FaceRecognitionUnreadCount)
	r.PUT("/face-recognition/alerts/:id/read", h.FaceRecognitionMarkRead)
	r.PUT("/face-recognition/alerts/:id/resolve", h.FaceRecognitionResolve)
	r.GET("/metrics/json", h.Metrics)
	r.GET("/get-fleet-owners-api-config", h.FleetOwnersAPIConfig)
}

func (h *OperationsHandler) ListKind(kind string) gin.HandlerFunc {
	return func(c *gin.Context) { h.listKind(c, kind, "") }
}

func (h *OperationsHandler) ListKindWithStatus(kind, status string) gin.HandlerFunc {
	return func(c *gin.Context) { h.listKind(c, kind, status) }
}

func (h *OperationsHandler) listKind(c *gin.Context, kind, status string) {
	where := "kind = ?"
	args := []interface{}{kind}
	if status != "" {
		where += " AND status = ?"
		args = append(args, status)
	}
	if q := strings.TrimSpace(c.Query("q")); q != "" {
		where += " AND payload_json LIKE ?"
		args = append(args, "%"+q+"%")
	}
	limit := queryInt(c, "limit", 50)
	if limit < 1 || limit > 200 {
		limit = 50
	}
	page := queryInt(c, "page", 1)
	if page < 1 {
		page = 1
	}
	offset := (page - 1) * limit
	var total int
	_ = h.DB.QueryRow(`SELECT COUNT(*) FROM app_records WHERE `+where, args...).Scan(&total)
	args = append(args, limit, offset)
	rows, err := h.DB.Query(`SELECT id, status, payload_json, created_at, updated_at FROM app_records WHERE `+where+` ORDER BY id DESC LIMIT ? OFFSET ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load records")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		data = append(data, scanRecord(rows))
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "data": data, "total": total, "page": page, "limit": limit})
}

func (h *OperationsHandler) GetKind(kind string) gin.HandlerFunc {
	return func(c *gin.Context) {
		row := h.DB.QueryRow(`SELECT id, status, payload_json, created_at, updated_at FROM app_records WHERE kind = ? AND id = ?`, kind, c.Param("id"))
		item := scanRecord(row)
		if len(item) == 0 {
			Success(c, nil)
			return
		}
		Success(c, item)
	}
}

func (h *OperationsHandler) CreateKind(kind string) gin.HandlerFunc {
	return func(c *gin.Context) {
		payload := map[string]interface{}{}
		_ = c.ShouldBindJSON(&payload)
		h.createRecord(c, kind, payload)
	}
}

func (h *OperationsHandler) createRecord(c *gin.Context, kind string, payload map[string]interface{}) {
	status := valueString(payload["status"])
	if status == "" {
		status = defaultRecordStatus(kind)
	}
	now := database.NowUTC()
	payload["created_at"] = firstNonEmpty(valueString(payload["created_at"]), now)
	payload["updated_at"] = now
	raw, _ := json.Marshal(payload)
	res, err := h.DB.Exec(`INSERT INTO app_records (kind, owner_id, status, payload_json, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)`,
		kind, middleware.GetUserID(c), status, string(raw), now, now)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to save record")
		return
	}
	id, _ := res.LastInsertId()
	payload["id"] = int(id)
	payload["status"] = status
	Success(c, payload)
}

func (h *OperationsHandler) UpdateKind(kind string) gin.HandlerFunc {
	return func(c *gin.Context) {
		payload := map[string]interface{}{}
		_ = c.ShouldBindJSON(&payload)
		status := valueString(payload["status"])
		if status == "" {
			status = valueString(payload["state"])
		}
		now := database.NowUTC()
		payload["updated_at"] = now
		raw, _ := json.Marshal(payload)
		_, err := h.DB.Exec(`
			UPDATE app_records SET payload_json = ?, status = COALESCE(NULLIF(?, ''), status), updated_at = ?
			WHERE kind = ? AND id = ?`, string(raw), status, now, kind, c.Param("id"))
		if err != nil {
			Error(c, http.StatusInternalServerError, "Failed to update record")
			return
		}
		payload["id"], _ = strconv.Atoi(c.Param("id"))
		Success(c, payload)
	}
}

func (h *OperationsHandler) UpdateKindStatus(kind, status string) gin.HandlerFunc {
	return func(c *gin.Context) {
		_, _ = h.DB.Exec(`UPDATE app_records SET status = ?, updated_at = ? WHERE kind = ? AND id = ?`, status, database.NowUTC(), kind, c.Param("id"))
		SuccessMessage(c, "Updated")
	}
}

func (h *OperationsHandler) UpdateRecordStatus(kind string) gin.HandlerFunc {
	return func(c *gin.Context) {
		payload := map[string]interface{}{}
		_ = c.ShouldBindJSON(&payload)
		status := firstNonEmpty(valueString(payload["status"]), valueString(payload["state"]))
		if status == "" {
			Error(c, http.StatusBadRequest, "status is required")
			return
		}
		item, err := h.patchRecord(kind, c.Param("id"), payload, status)
		if err != nil {
			Error(c, http.StatusNotFound, "Record not found")
			return
		}
		Success(c, item)
	}
}

func (h *OperationsHandler) UpdateInstallationSchedule(c *gin.Context) {
	payload := map[string]interface{}{}
	_ = c.ShouldBindJSON(&payload)
	status := firstNonEmpty(valueString(payload["status"]), "scheduled")
	item, err := h.patchRecord("installation", c.Param("id"), payload, status)
	if err != nil {
		Error(c, http.StatusNotFound, "Installation not found")
		return
	}
	Success(c, item)
}

func (h *OperationsHandler) patchRecord(kind, id string, patch map[string]interface{}, status string) (map[string]interface{}, error) {
	row := h.DB.QueryRow(`SELECT id, status, payload_json, created_at, updated_at FROM app_records WHERE kind = ? AND id = ?`, kind, id)
	item := scanRecord(row)
	if len(item) == 0 {
		return nil, sql.ErrNoRows
	}
	for key, value := range patch {
		item[key] = value
	}
	now := database.NowUTC()
	item["status"] = status
	item["updated_at"] = now
	raw, _ := json.Marshal(item)
	_, err := h.DB.Exec(`UPDATE app_records SET payload_json = ?, status = ?, updated_at = ? WHERE kind = ? AND id = ?`, string(raw), status, now, kind, id)
	if err != nil {
		return nil, err
	}
	return item, nil
}

func (h *OperationsHandler) DeleteKind(kind string) gin.HandlerFunc {
	return func(c *gin.Context) {
		_, _ = h.DB.Exec(`DELETE FROM app_records WHERE kind = ? AND id = ?`, kind, c.Param("id"))
		SuccessMessage(c, "Deleted")
	}
}

func (h *OperationsHandler) TeamMembers(c *gin.Context) {
	role := c.Query("role")
	where := "status = 1"
	args := []interface{}{}
	if role != "" && role != "all" {
		where += " AND role = ?"
		args = append(args, role)
	}
	rows, err := h.DB.Query(`SELECT id, name, last_name, email, role, phone, fleet_name, created_at, updated_at FROM users WHERE `+where+` ORDER BY id DESC`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load team members")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id int
		var name, last, email, role, phone, fleet, created, updated string
		_ = rows.Scan(&id, &name, &last, &email, &role, &phone, &fleet, &created, &updated)
		data = append(data, map[string]interface{}{"id": id, "name": name, "last_name": last, "email": email, "role": role, "phone": phone, "fleet_name": fleet, "created_at": created, "updated_at": updated})
	}
	Success(c, data)
}

func (h *OperationsHandler) CreateTeamMember(c *gin.Context) {
	var req map[string]interface{}
	_ = c.ShouldBindJSON(&req)
	email := strings.TrimSpace(strings.ToLower(valueString(req["email"])))
	password := firstNonEmpty(valueString(req["password"]), "password123")
	if email == "" {
		Error(c, http.StatusBadRequest, "email is required")
		return
	}
	hash, _ := bcrypt.GenerateFromPassword([]byte(password), bcrypt.DefaultCost)
	now := database.NowUTC()
	res, err := h.DB.Exec(`INSERT INTO users (name, last_name, email, password_hash, phone, fleet_name, role, status, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)`,
		valueString(req["name"]), valueString(req["last_name"]), email, string(hash), valueString(req["phone"]), valueString(req["fleet_name"]), firstNonEmpty(valueString(req["role"]), "fleet_owner"), now, now)
	if err != nil {
		Error(c, http.StatusConflict, "Email already exists")
		return
	}
	id, _ := res.LastInsertId()
	req["id"] = int(id)
	Success(c, req)
}

func (h *OperationsHandler) UpdateTeamMember(c *gin.Context) {
	var req map[string]interface{}
	_ = c.ShouldBindJSON(&req)
	_, err := h.DB.Exec(`UPDATE users SET name = COALESCE(NULLIF(?, ''), name), last_name = COALESCE(NULLIF(?, ''), last_name), phone = COALESCE(NULLIF(?, ''), phone), role = COALESCE(NULLIF(?, ''), role), fleet_name = COALESCE(NULLIF(?, ''), fleet_name), updated_at = ? WHERE id = ?`,
		valueString(req["name"]), valueString(req["last_name"]), valueString(req["phone"]), valueString(req["role"]), valueString(req["fleet_name"]), database.NowUTC(), c.Param("id"))
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to update team member")
		return
	}
	Success(c, req)
}

func (h *OperationsHandler) DeleteTeamMember(c *gin.Context) {
	_, _ = h.DB.Exec(`UPDATE users SET status = 0, updated_at = ? WHERE id = ?`, database.NowUTC(), c.Param("id"))
	SuccessMessage(c, "Team member disabled")
}

func (h *OperationsHandler) ResetTeamPassword(c *gin.Context) {
	var req struct {
		Password string `json:"password"`
	}
	_ = c.ShouldBindJSON(&req)
	if req.Password == "" {
		req.Password = "password123"
	}
	hash, _ := bcrypt.GenerateFromPassword([]byte(req.Password), bcrypt.DefaultCost)
	_, _ = h.DB.Exec(`UPDATE users SET password_hash = ?, updated_at = ? WHERE id = ?`, string(hash), database.NowUTC(), c.Param("id"))
	SuccessMessage(c, "Password reset")
}

func (h *OperationsHandler) InventoryStats(c *gin.Context) {
	Success(c, gin.H{
		"total_manufactured":  countRecords(h.DB, "inventory", "manufactured"),
		"total_qc_failed":     countRecords(h.DB, "inventory", "qc_failed"),
		"total_ready_to_ship": countRecords(h.DB, "inventory", "ready_to_ship"),
		"total_linked":        countRecords(h.DB, "device_link", ""),
		"total_installed":     countRecords(h.DB, "installation", "installed"),
	})
}

func (h *OperationsHandler) InstallationDashboard(c *gin.Context) {
	Success(c, gin.H{
		"pending":     countRecords(h.DB, "installation", "pending"),
		"in_progress": countRecords(h.DB, "installation", "in_progress"),
		"installed":   countRecords(h.DB, "installation", "installed"),
		"orders":      countRecords(h.DB, "order", "pending"),
	})
}

func (h *OperationsHandler) OrderStats(c *gin.Context) {
	Success(c, gin.H{
		"total_orders":   countRecords(h.DB, "order", ""),
		"pending_orders": countRecords(h.DB, "order", "pending"),
		"completed":      countRecords(h.DB, "order", "completed"),
		"leads":          countRecords(h.DB, "lead", ""),
	})
}

func (h *OperationsHandler) InstalledVehicles(c *gin.Context) {
	rows, err := h.DB.Query(`SELECT v.id, v.vehicle_code, v.vehicle_name, v.plate_number, v.vehicle_image, v.owner_id, u.fleet_name, v.created_at, v.updated_at FROM vehicles v LEFT JOIN users u ON u.id = v.owner_id ORDER BY v.id DESC LIMIT ?`, queryInt(c, "limit", 50))
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load installed vehicles")
		return
	}
	defer rows.Close()
	items := []map[string]interface{}{}
	for rows.Next() {
		var id int
		var code, name, plate, image, created, updated string
		var ownerID sql.NullInt64
		var fleet sql.NullString
		_ = rows.Scan(&id, &code, &name, &plate, &image, &ownerID, &fleet, &created, &updated)
		item := map[string]interface{}{"id": id, "vehicle_code": code, "vehicle_name": name, "plate_number": plate, "vehicle_image": image, "fleet_name": fleet.String, "created_at": created, "updated_at": updated, "status": "installed"}
		if ownerID.Valid {
			item["owner_id"] = int(ownerID.Int64)
		}
		items = append(items, item)
	}
	Success(c, gin.H{"items": items, "page": queryInt(c, "page", 1), "limit": queryInt(c, "limit", 50), "total": len(items)})
}

func (h *OperationsHandler) CreateInstallationVehicle(c *gin.Context) {
	vehicleH := &VehicleHandler{DB: h.DB}
	vehicleH.CreateVehicle(c)
}

func (h *OperationsHandler) FleetOwnersSearch(c *gin.Context) {
	h.usersByRole(c, "fleet_owner")
}

func (h *OperationsHandler) Installers(c *gin.Context) {
	h.usersByRole(c, "installation")
}

func (h *OperationsHandler) Manufacturers(c *gin.Context) {
	h.usersByRole(c, "manufacturer")
}

func (h *OperationsHandler) usersByRole(c *gin.Context, role string) {
	q := strings.TrimSpace(c.Query("q"))
	like := "%" + q + "%"
	rows, err := h.DB.Query(`SELECT id, name, last_name, email, fleet_name FROM users WHERE role = ? AND (? = '' OR name LIKE ? OR email LIKE ? OR fleet_name LIKE ?) ORDER BY id DESC LIMIT 50`, role, q, like, like, like)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load users")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id int
		var name, last, email, fleet string
		_ = rows.Scan(&id, &name, &last, &email, &fleet)
		data = append(data, map[string]interface{}{"id": id, "name": strings.TrimSpace(name + " " + last), "email": email, "fleet_name": fleet})
	}
	Success(c, data)
}

func (h *OperationsHandler) SearchUnlinkedDevices(c *gin.Context) {
	q := strings.TrimSpace(c.Query("q"))
	like := "%" + q + "%"
	rows, err := h.DB.Query(`SELECT id, device_id, device_type, state, status, created_at, updated_at FROM devices WHERE vehicle_id IS NULL AND owner_id IS NULL AND (? = '' OR device_id LIKE ? OR serial_number LIKE ?) ORDER BY id DESC LIMIT ?`, q, like, like, queryInt(c, "limit", 20))
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load devices")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id int
		var deviceID, deviceType, state, status, created, updated string
		_ = rows.Scan(&id, &deviceID, &deviceType, &state, &status, &created, &updated)
		data = append(data, map[string]interface{}{"id": id, "device_id": deviceID, "device_type": deviceType, "state": state, "status": status, "created_at": created, "updated_at": updated})
	}
	Success(c, data)
}

func (h *OperationsHandler) AssignInstallationDevice(c *gin.Context) {
	var req struct {
		DeviceID        string `json:"device_id"`
		FleetOwnerEmail string `json:"fleet_owner_email"`
		FleetOwnerID    int    `json:"fleet_owner_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid request")
		return
	}
	req.DeviceID = strings.TrimSpace(req.DeviceID)
	req.FleetOwnerEmail = strings.TrimSpace(strings.ToLower(req.FleetOwnerEmail))
	if req.DeviceID == "" {
		Error(c, http.StatusBadRequest, "device_id is required")
		return
	}

	var ownerID int
	var ownerName, ownerEmail string
	if req.FleetOwnerID > 0 {
		_ = h.DB.QueryRow(`SELECT id, name, email FROM users WHERE id = ?`, req.FleetOwnerID).Scan(&ownerID, &ownerName, &ownerEmail)
	} else if req.FleetOwnerEmail != "" {
		_ = h.DB.QueryRow(`SELECT id, name, email FROM users WHERE lower(email) = ?`, req.FleetOwnerEmail).Scan(&ownerID, &ownerName, &ownerEmail)
	}
	if ownerID == 0 {
		Error(c, http.StatusNotFound, "Fleet owner not found")
		return
	}

	var rowID int
	if err := h.DB.QueryRow(`SELECT id FROM devices WHERE device_id = ?`, req.DeviceID).Scan(&rowID); err != nil {
		Error(c, http.StatusNotFound, "Device not found")
		return
	}
	now := database.NowUTC()
	_, err := h.DB.Exec(`UPDATE devices SET owner_id = ?, fleet_id = ?, state = 'assigned', status = 'assigned', updated_at = ? WHERE id = ?`,
		ownerID, ownerID, now, rowID)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to assign device")
		return
	}
	payload := map[string]interface{}{
		"device_id": req.DeviceID,
		"status":    "scheduled",
		"fleet_owner": gin.H{
			"id":    ownerID,
			"name":  ownerName,
			"email": ownerEmail,
		},
	}
	h.createRecord(c, "installation", payload)
}

func (h *OperationsHandler) VerifyInstallationData(c *gin.Context) {
	Success(c, gin.H{"id": c.Param("id"), "valid": true})
}

func (h *OperationsHandler) BatchBarcodes(c *gin.Context) {
	Success(c, []interface{}{})
}

func (h *OperationsHandler) PiDevices(c *gin.Context) {
	(&DeviceHandler{DB: h.DB}).ListDevices(c)
}

func (h *OperationsHandler) PiDeviceStatus(c *gin.Context) {
	device, err := (&DeviceHandler{DB: h.DB}).deviceByIDString(c.Param("id"))
	if err != nil {
		Error(c, http.StatusNotFound, "Device not found")
		return
	}
	Success(c, device)
}

func (h *OperationsHandler) PiCommand(c *gin.Context) {
	payload := map[string]interface{}{}
	_ = c.ShouldBindJSON(&payload)
	payload["device_id"] = c.Param("id")
	h.createRecord(c, "pi_command", payload)
}

func (h *OperationsHandler) PiResponse(c *gin.Context) {
	Success(c, gin.H{"device_id": c.Param("id"), "response": gin.H{}, "timestamp": 0})
}

func (h *OperationsHandler) PiMetrics(c *gin.Context) {
	Success(c, gin.H{"cpu_percent": 0, "cpu_temp": 0, "mem_total_mb": 0, "mem_used_mb": 0, "mem_percent": 0, "disk_total_gb": 0, "disk_used_gb": 0, "disk_percent": 0, "updated_at": 0})
}

func (h *OperationsHandler) OTAUpload(c *gin.Context) {
	payload := map[string]interface{}{
		"filename":      c.PostForm("filename"),
		"version":       c.PostForm("version"),
		"type":          firstNonEmpty(c.PostForm("type"), "single_file"),
		"target_path":   c.PostForm("target_path"),
		"description":   c.PostForm("description"),
		"release_notes": c.PostForm("release_notes"),
		"min_version":   c.PostForm("min_version"),
	}
	if file, err := c.FormFile("file"); err == nil {
		payload["filename"] = file.Filename
		payload["size"] = file.Size
	}
	h.createRecord(c, "ota_file", payload)
}

func (h *OperationsHandler) OTADownload(c *gin.Context) {
	Success(c, gin.H{"download_url": ""})
}

func (h *OperationsHandler) OTAStats(c *gin.Context) {
	Success(c, gin.H{"files": countRecords(h.DB, "ota_file", ""), "deployments": countRecords(h.DB, "ota_deployment", "")})
}

func (h *OperationsHandler) OTADeploy(c *gin.Context) {
	payload := map[string]interface{}{}
	_ = c.ShouldBindJSON(&payload)
	deviceIDs, _ := payload["device_ids"].([]interface{})
	deployments := []map[string]interface{}{}
	if len(deviceIDs) == 0 {
		h.createRecord(c, "ota_deployment", payload)
		return
	}
	for _, id := range deviceIDs {
		p := map[string]interface{}{"ota_file_id": payload["ota_file_id"], "device_id": id, "status": "pending"}
		raw, _ := json.Marshal(p)
		now := database.NowUTC()
		res, _ := h.DB.Exec(`INSERT INTO app_records (kind, owner_id, status, payload_json, created_at, updated_at) VALUES ('ota_deployment', ?, 'pending', ?, ?, ?)`, middleware.GetUserID(c), string(raw), now, now)
		recordID, _ := res.LastInsertId()
		p["id"] = int(recordID)
		deployments = append(deployments, p)
	}
	c.JSON(http.StatusOK, gin.H{"success": true, "deployments": deployments, "data": deployments})
}

func (h *OperationsHandler) DeviceVersion(c *gin.Context) {
	Success(c, gin.H{"device_id": c.Param("id"), "current_version": "", "target_version": "", "updated_at": database.NowUTC()})
}

func (h *OperationsHandler) DeviceVersions(c *gin.Context) {
	Success(c, []interface{}{})
}

func (h *OperationsHandler) CheckUpdates(c *gin.Context) {
	Success(c, gin.H{"has_update": false, "device_id": c.Query("device_id"), "current_version": c.Query("current_version")})
}

func (h *OperationsHandler) LatestBundle(c *gin.Context) {
	row := h.DB.QueryRow(`SELECT id, status, payload_json, created_at, updated_at FROM app_records WHERE kind = 'ota_file' AND payload_json LIKE '%"bundle"%' ORDER BY id DESC LIMIT 1`)
	item := scanRecord(row)
	Success(c, item)
}

func (h *OperationsHandler) BarcodeValidate(c *gin.Context) {
	var req struct {
		Token string `json:"token"`
	}
	_ = c.ShouldBindJSON(&req)
	result, err := decodeBarcodeToken(req.Token)
	if err != nil {
		Success(c, gin.H{"valid": false, "error": err.Error()})
		return
	}
	Success(c, result)
}

func (h *OperationsHandler) BarcodeGenerate(c *gin.Context) {
	var req struct {
		Type          string                 `json:"type"`
		Identifier    string                 `json:"identifier"`
		Meta          map[string]interface{} `json:"meta"`
		ExpiryMinutes int                    `json:"expiry_minutes"`
	}
	_ = c.ShouldBindJSON(&req)
	if req.Type == "" || req.Identifier == "" {
		Error(c, http.StatusBadRequest, "type and identifier are required")
		return
	}
	if req.ExpiryMinutes <= 0 {
		req.ExpiryMinutes = 5
	}
	token, payload, err := encodeBarcodeToken(req.Type, req.Identifier, req.Meta, req.ExpiryMinutes)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to generate token")
		return
	}
	payload["token"] = token
	Success(c, payload)
}

func (h *OperationsHandler) BarcodeKey(c *gin.Context) {
	Success(c, gin.H{"key": base64.StdEncoding.EncodeToString(barcodeKeyBytes()), "key_id": "dev-master"})
}

func (h *OperationsHandler) FaceRecognitionAlerts(c *gin.Context) {
	limit := queryInt(c, "limit", 20)
	if limit < 1 || limit > 100 {
		limit = 20
	}
	page := queryInt(c, "page", 1)
	if page < 1 {
		page = 1
	}
	offset := (page - 1) * limit
	rows, err := h.DB.Query(`
		SELECT e.id, COALESCE(e.vehicle_id,0), e.owner_id, e.event_type, COALESCE(e.image_url,''), e.created_at,
		       COALESCE(v.vehicle_name,''), COALESCE(v.plate_number,'')
		FROM aps_events e
		LEFT JOIN vehicles v ON v.id = e.vehicle_id
		WHERE lower(e.event_type) IN ('no_face','noface','unrecognized_driver','unknown_face')
		ORDER BY e.id DESC LIMIT ? OFFSET ?`, limit, offset)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load alerts")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id, vehicleID, ownerID int
		var eventType, imageURL, created, vehicleName, plate string
		_ = rows.Scan(&id, &vehicleID, &ownerID, &eventType, &imageURL, &created, &vehicleName, &plate)
		data = append(data, map[string]interface{}{
			"id": id, "vehicle_id": vehicleID, "owner_id": ownerID,
			"alert_type": eventType, "message": faceAlertMessage(eventType),
			"image_url": imageURL, "is_read": false, "is_resolved": false,
			"created_at": created,
			"vehicle":    gin.H{"id": vehicleID, "vehicle_name": vehicleName, "plate_number": plate},
		})
	}
	var total int
	_ = h.DB.QueryRow(`SELECT COUNT(*) FROM aps_events WHERE lower(event_type) IN ('no_face','noface','unrecognized_driver','unknown_face')`).Scan(&total)
	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    data,
		"pagination": gin.H{
			"page": page, "limit": limit, "total": total,
			"totalPages": (total + limit - 1) / limit,
		},
	})
}

func (h *OperationsHandler) FaceRecognitionUnreadCount(c *gin.Context) {
	var count int
	_ = h.DB.QueryRow(`SELECT COUNT(*) FROM aps_events WHERE lower(event_type) IN ('no_face','noface','unrecognized_driver','unknown_face')`).Scan(&count)
	c.JSON(http.StatusOK, gin.H{"success": true, "count": count})
}

func (h *OperationsHandler) FaceRecognitionMarkRead(c *gin.Context) {
	SuccessMessage(c, "Alert marked read")
}

func (h *OperationsHandler) FaceRecognitionResolve(c *gin.Context) {
	SuccessMessage(c, "Alert resolved")
}

func (h *OperationsHandler) Metrics(c *gin.Context) {
	Success(c, gin.H{"devices": countDevices(h.DB), "orders": countRecords(h.DB, "order", ""), "leads": countRecords(h.DB, "lead", ""), "installations": countRecords(h.DB, "installation", "")})
}

func (h *OperationsHandler) FleetOwnersAPIConfig(c *gin.Context) {
	rows, err := h.DB.Query(`SELECT id, name, email, api_url, interval_sec, is_api FROM users WHERE role = 'fleet_owner' ORDER BY id DESC`)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load fleet owners")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id, interval, isAPI int
		var name, email, apiURL string
		_ = rows.Scan(&id, &name, &email, &apiURL, &interval, &isAPI)
		data = append(data, map[string]interface{}{"id": id, "name": name, "email": email, "api_url": apiURL, "interval": interval, "is_api": isAPI == 1})
	}
	Success(c, data)
}

func scanRecord(row rowScanner) map[string]interface{} {
	var id int
	var status, raw, created, updated string
	if err := row.Scan(&id, &status, &raw, &created, &updated); err != nil {
		return map[string]interface{}{}
	}
	item := map[string]interface{}{}
	_ = json.Unmarshal([]byte(raw), &item)
	item["id"] = id
	item["status"] = status
	item["created_at"] = firstNonEmpty(valueString(item["created_at"]), created)
	item["updated_at"] = firstNonEmpty(valueString(item["updated_at"]), updated)
	return item
}

func countRecords(db *database.DB, kind, status string) int {
	var count int
	if status == "" {
		_ = db.QueryRow(`SELECT COUNT(*) FROM app_records WHERE kind = ?`, kind).Scan(&count)
	} else {
		_ = db.QueryRow(`SELECT COUNT(*) FROM app_records WHERE kind = ? AND status = ?`, kind, status).Scan(&count)
	}
	return count
}

func countDevices(db *database.DB) int {
	var count int
	_ = db.QueryRow(`SELECT COUNT(*) FROM devices`).Scan(&count)
	return count
}

func defaultRecordStatus(kind string) string {
	switch kind {
	case "order", "installation", "ota_deployment":
		return "pending"
	case "lead":
		return "new"
	case "inventory":
		return "manufactured"
	default:
		return "active"
	}
}

func barcodeKeyBytes() []byte {
	return []byte("0123456789abcdef0123456789abcdef")
}

func encodeBarcodeToken(tokenType, identifier string, meta map[string]interface{}, expiryMinutes int) (string, map[string]interface{}, error) {
	now := time.Now().UTC().Unix()
	payload := map[string]interface{}{
		"t":   tokenType,
		"id":  identifier,
		"iat": now,
		"exp": now + int64(expiryMinutes*60),
		"jti": randomToken(8),
		"kid": "dev-master",
	}
	if meta != nil {
		payload["m"] = meta
	}
	raw, _ := json.Marshal(payload)
	block, err := aes.NewCipher(barcodeKeyBytes())
	if err != nil {
		return "", nil, err
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return "", nil, err
	}
	nonce := make([]byte, gcm.NonceSize())
	if _, err := rand.Read(nonce); err != nil {
		return "", nil, err
	}
	ciphertext := gcm.Seal(nil, nonce, raw, nil)
	token := "v1." + base64.RawURLEncoding.EncodeToString(nonce) + "." + base64.RawURLEncoding.EncodeToString(ciphertext)
	return token, map[string]interface{}{
		"valid":      true,
		"type":       tokenType,
		"identifier": identifier,
		"meta":       meta,
		"expires_in": expiryMinutes * 60,
	}, nil
}

func decodeBarcodeToken(token string) (map[string]interface{}, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 3 || parts[0] != "v1" {
		return nil, errors.New("invalid token format")
	}
	nonce, err := decodeBase64URL(parts[1])
	if err != nil {
		return nil, err
	}
	ciphertext, err := decodeBase64URL(parts[2])
	if err != nil {
		return nil, err
	}
	block, err := aes.NewCipher(barcodeKeyBytes())
	if err != nil {
		return nil, err
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return nil, err
	}
	raw, err := gcm.Open(nil, nonce, ciphertext, nil)
	if err != nil {
		return nil, err
	}
	payload := map[string]interface{}{}
	if err := json.Unmarshal(raw, &payload); err != nil {
		return nil, err
	}
	exp := int64(0)
	switch v := payload["exp"].(type) {
	case float64:
		exp = int64(v)
	case int64:
		exp = v
	case int:
		exp = int64(v)
	}
	now := time.Now().UTC().Unix()
	if exp > 0 && exp < now {
		return nil, errors.New("token expired")
	}
	meta, _ := payload["m"].(map[string]interface{})
	return map[string]interface{}{
		"valid":      true,
		"type":       valueString(payload["t"]),
		"identifier": valueString(payload["id"]),
		"meta":       meta,
		"expires_in": int(exp - now),
	}, nil
}

func decodeBase64URL(value string) ([]byte, error) {
	if decoded, err := base64.RawURLEncoding.DecodeString(value); err == nil {
		return decoded, nil
	}
	return base64.URLEncoding.DecodeString(value)
}

func faceAlertMessage(eventType string) string {
	switch normalizeEventKey(eventType) {
	case "no_face":
		return "No face detected for this vehicle"
	default:
		return "Unrecognized driver detected"
	}
}
