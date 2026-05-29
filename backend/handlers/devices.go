package handlers

import (
	"database/sql"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
)

// DeviceHandler manages fleet hardware devices.
type DeviceHandler struct {
	DB *database.DB
}

func (h *DeviceHandler) CreateDevice(c *gin.Context) {
	var req struct {
		DeviceType string `json:"device_type"`
		OwnerID    int    `json:"owner_id"`
	}
	_ = c.ShouldBindJSON(&req)
	if req.DeviceType == "" {
		req.DeviceType = "DC"
	}
	deviceID := fmt.Sprintf("%s-%s-%s", strings.ToUpper(req.DeviceType), time.Now().UTC().Format("20060102"), randomToken(4))
	accessToken := randomToken(16)
	now := database.NowUTC()
	state := "manufactured"
	status := "available"
	var owner interface{}
	if req.OwnerID > 0 {
		owner = req.OwnerID
		state = "assigned"
		status = "assigned"
	}

	res, err := h.DB.Exec(`
		INSERT INTO devices (device_id, device_type, access_token, timestamp, state, status, owner_id, fleet_id, created_at, updated_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		deviceID, req.DeviceType, accessToken, now, state, status, owner, owner, now, now)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to create device")
		return
	}
	id, _ := res.LastInsertId()
	device, err := h.deviceByID(int(id))
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load device")
		return
	}
	Success(c, device)
}

func (h *DeviceHandler) ListDevices(c *gin.Context) {
	h.listDevices(c, false)
}

func (h *DeviceHandler) SearchDevices(c *gin.Context) {
	h.listDevices(c, true)
}

func (h *DeviceHandler) listDevices(c *gin.Context, fromBody bool) {
	page := queryInt(c, "page", 1)
	limit := queryInt(c, "limit", 50)
	if limit < 1 || limit > 200 {
		limit = 50
	}
	if page < 1 {
		page = 1
	}
	search := strings.TrimSpace(c.Query("q"))
	if search == "" {
		search = strings.TrimSpace(c.Query("query"))
	}
	if fromBody {
		var req struct {
			Query string `json:"query"`
		}
		_ = c.ShouldBindJSON(&req)
		if req.Query != "" {
			search = req.Query
		}
	}

	where := "1=1"
	args := []interface{}{}
	if !middleware.IsAdmin(c) {
		uid := middleware.GetUserID(c)
		where += " AND d.owner_id = ?"
		args = append(args, uid)
	}
	if search != "" {
		like := "%" + search + "%"
		where += " AND (d.device_id LIKE ? OR d.serial_number LIKE ? OR d.device_type LIKE ?)"
		args = append(args, like, like, like)
	}

	offset := (page - 1) * limit
	args = append(args, limit, offset)
	rows, err := h.DB.Query(`
		SELECT d.id, d.device_id, d.device_type, d.access_token, d.timestamp, d.state, d.status,
		       d.owner_id, d.fleet_id, d.vehicle_id, d.first_data_at, d.last_data_received_at,
		       d.created_at, d.updated_at, u.name, u.email
		FROM devices d
		LEFT JOIN users u ON u.id = d.owner_id
		WHERE `+where+`
		ORDER BY d.id DESC LIMIT ? OFFSET ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load devices")
		return
	}
	defer rows.Close()

	data := []map[string]interface{}{}
	for rows.Next() {
		item := scanDeviceMap(rows)
		data = append(data, item)
	}
	Success(c, data)
}

func (h *DeviceHandler) AssignDevice(c *gin.Context) {
	var req struct {
		DeviceID interface{} `json:"device_id"`
		UserID   int         `json:"user_id"`
		OwnerID  int         `json:"owner_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid request")
		return
	}
	ownerID := req.UserID
	if ownerID == 0 {
		ownerID = req.OwnerID
	}
	if ownerID == 0 {
		Error(c, http.StatusBadRequest, "user_id is required")
		return
	}

	id, deviceString := parseDeviceIdentifier(req.DeviceID)
	where := "id = ?"
	arg := interface{}(id)
	if id == 0 && deviceString != "" {
		where = "device_id = ?"
		arg = deviceString
	}
	now := database.NowUTC()
	res, err := h.DB.Exec(`UPDATE devices SET owner_id = ?, fleet_id = ?, state = 'assigned', status = 'assigned', updated_at = ? WHERE `+where,
		ownerID, ownerID, now, arg)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to assign device")
		return
	}
	affected, _ := res.RowsAffected()
	if affected == 0 {
		Error(c, http.StatusNotFound, "Device not found")
		return
	}

	var deviceID, accessToken string
	var rowID int
	_ = h.DB.QueryRow(`SELECT id, device_id, access_token FROM devices WHERE `+where, arg).Scan(&rowID, &deviceID, &accessToken)
	Success(c, gin.H{"id": rowID, "device_id": rowID, "device_string": deviceID, "user_id": ownerID, "access_token": accessToken, "created_at": now})
}

func (h *DeviceHandler) UnassignDevice(c *gin.Context) {
	id := c.Param("id")
	_, err := h.DB.Exec(`UPDATE devices SET owner_id = NULL, fleet_id = NULL, state = 'manufactured', status = 'available', updated_at = ? WHERE id = ?`, database.NowUTC(), id)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to unassign device")
		return
	}
	SuccessMessage(c, "Device unassigned")
}

func (h *DeviceHandler) UnassignDeviceInfo(c *gin.Context) {
	id := c.Param("id")
	device, err := h.deviceByIDString(id)
	if err != nil {
		Error(c, http.StatusNotFound, "Device not found")
		return
	}
	vehicleID, _ := device["vehicle_id"].(int)
	data := gin.H{
		"device_id":          device["id"],
		"device_string":      device["device_id"],
		"owner_id":           device["owner_id"],
		"is_assigned":        device["owner_id"] != nil,
		"has_linked_vehicle": vehicleID > 0,
	}
	if vehicleID > 0 {
		var name, plate string
		_ = h.DB.QueryRow(`SELECT vehicle_name, plate_number FROM vehicles WHERE id = ?`, vehicleID).Scan(&name, &plate)
		data["linked_vehicle"] = gin.H{"id": vehicleID, "name": name, "plate_number": plate}
	}
	Success(c, data)
}

func (h *DeviceHandler) DeleteDevice(c *gin.Context) {
	id := c.Param("id")
	_, err := h.DB.Exec(`DELETE FROM devices WHERE id = ?`, id)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to delete device")
		return
	}
	SuccessMessage(c, "Device deleted")
}

func (h *DeviceHandler) SearchUsers(c *gin.Context) {
	q := strings.TrimSpace(c.Query("q"))
	like := "%" + q + "%"
	rows, err := h.DB.Query(`
		SELECT id, name, last_name, email, role, fleet_name
		FROM users
		WHERE (? = '' OR name LIKE ? OR last_name LIKE ? OR email LIKE ? OR fleet_name LIKE ?)
		ORDER BY id DESC LIMIT 50`, q, like, like, like, like)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to search users")
		return
	}
	defer rows.Close()
	data := []map[string]interface{}{}
	for rows.Next() {
		var id int
		var name, last, email, role, fleet string
		_ = rows.Scan(&id, &name, &last, &email, &role, &fleet)
		data = append(data, map[string]interface{}{
			"id": id, "name": strings.TrimSpace(name + " " + last), "email": email,
			"role": role, "fleet_name": fleet,
		})
	}
	Success(c, data)
}

func (h *DeviceHandler) deviceByID(id int) (map[string]interface{}, error) {
	row := h.DB.QueryRow(`
		SELECT d.id, d.device_id, d.device_type, d.access_token, d.timestamp, d.state, d.status,
		       d.owner_id, d.fleet_id, d.vehicle_id, d.first_data_at, d.last_data_received_at,
		       d.created_at, d.updated_at, u.name, u.email
		FROM devices d
		LEFT JOIN users u ON u.id = d.owner_id
		WHERE d.id = ?`, id)
	return scanDeviceRow(row)
}

func (h *DeviceHandler) deviceByIDString(id string) (map[string]interface{}, error) {
	row := h.DB.QueryRow(`
		SELECT d.id, d.device_id, d.device_type, d.access_token, d.timestamp, d.state, d.status,
		       d.owner_id, d.fleet_id, d.vehicle_id, d.first_data_at, d.last_data_received_at,
		       d.created_at, d.updated_at, u.name, u.email
		FROM devices d
		LEFT JOIN users u ON u.id = d.owner_id
		WHERE d.id = ?`, id)
	return scanDeviceRow(row)
}

type rowScanner interface {
	Scan(dest ...interface{}) error
}

func scanDeviceRow(row rowScanner) (map[string]interface{}, error) {
	var id int
	var deviceID, deviceType, accessToken, timestamp, state, status, created, updated string
	var ownerID, fleetID, vehicleID sql.NullInt64
	var firstData, lastData, ownerName, ownerEmail sql.NullString
	err := row.Scan(&id, &deviceID, &deviceType, &accessToken, &timestamp, &state, &status, &ownerID, &fleetID, &vehicleID, &firstData, &lastData, &created, &updated, &ownerName, &ownerEmail)
	if err != nil {
		return nil, err
	}
	item := map[string]interface{}{
		"id": id, "device_id": deviceID, "device_type": deviceType, "access_token": accessToken,
		"timestamp": timestamp, "state": state, "status": status,
		"created_at": created, "updated_at": updated,
	}
	if ownerID.Valid {
		item["owner_id"] = int(ownerID.Int64)
	}
	if fleetID.Valid {
		item["fleet_id"] = int(fleetID.Int64)
	}
	if vehicleID.Valid {
		item["vehicle_id"] = int(vehicleID.Int64)
	}
	if firstData.Valid {
		item["first_data_at"] = firstData.String
	}
	if lastData.Valid {
		item["last_data_received_at"] = lastData.String
	}
	if ownerName.Valid {
		item["owner_name"] = ownerName.String
	}
	if ownerEmail.Valid {
		item["owner_email"] = ownerEmail.String
	}
	return item, nil
}

func scanDeviceMap(row rowScanner) map[string]interface{} {
	item, err := scanDeviceRow(row)
	if err != nil {
		return map[string]interface{}{}
	}
	return item
}

func parseDeviceIdentifier(value interface{}) (int, string) {
	switch v := value.(type) {
	case float64:
		return int(v), ""
	case int:
		return v, ""
	case string:
		if parsed, err := strconv.Atoi(v); err == nil {
			return parsed, ""
		}
		return 0, v
	default:
		return 0, ""
	}
}
