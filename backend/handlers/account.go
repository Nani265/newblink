package handlers

import (
	"database/sql"
	"encoding/json"
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
	"github.com/sapience/newblink-backend/models"
	"golang.org/x/crypto/bcrypt"
)

// AccountHandler handles profile, settings, and notifications.
type AccountHandler struct {
	DB *database.DB
}

func (h *AccountHandler) Profile(c *gin.Context) {
	uid := middleware.GetUserID(c)
	user, err := models.GetUserByID(h.DB, uid)
	if err != nil {
		Error(c, http.StatusNotFound, "User not found")
		return
	}
	Success(c, user.UserJSON())
}

func (h *AccountHandler) UpdateProfile(c *gin.Context) {
	uid := middleware.GetUserID(c)
	var req struct {
		Name       string `json:"name"`
		LastName   string `json:"last_name"`
		Phone      string `json:"phone"`
		PhoneCode  string `json:"phone_code"`
		ProfilePic string `json:"profile_pic"`
		FleetImage string `json:"fleet_image"`
		FleetName  string `json:"fleet_name"`
	}
	_ = c.ShouldBindJSON(&req)
	now := database.NowUTC()
	_, err := h.DB.Exec(`
		UPDATE users
		SET name = COALESCE(NULLIF(?, ''), name),
		    last_name = COALESCE(NULLIF(?, ''), last_name),
		    phone = COALESCE(NULLIF(?, ''), phone),
		    phone_code = COALESCE(NULLIF(?, ''), phone_code),
		    profile_pic = COALESCE(NULLIF(?, ''), profile_pic),
		    fleet_image = COALESCE(NULLIF(?, ''), fleet_image),
		    fleet_name = COALESCE(NULLIF(?, ''), fleet_name),
		    updated_at = ?
		WHERE id = ?`,
		req.Name, req.LastName, req.Phone, req.PhoneCode, req.ProfilePic, req.FleetImage, req.FleetName, now, uid)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to update profile")
		return
	}
	h.Profile(c)
}

func (h *AccountHandler) ChangePassword(c *gin.Context) {
	uid := middleware.GetUserID(c)
	var req struct {
		CurrentPassword string `json:"current_password"`
		NewPassword     string `json:"new_password"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || len(req.NewPassword) < 6 {
		Error(c, http.StatusBadRequest, "Invalid password request")
		return
	}

	var hash string
	if err := h.DB.QueryRow(`SELECT password_hash FROM users WHERE id = ?`, uid).Scan(&hash); err != nil {
		Error(c, http.StatusNotFound, "User not found")
		return
	}
	if err := bcrypt.CompareHashAndPassword([]byte(hash), []byte(req.CurrentPassword)); err != nil {
		Error(c, http.StatusUnauthorized, "Current password is incorrect")
		return
	}
	newHash, err := bcrypt.GenerateFromPassword([]byte(req.NewPassword), bcrypt.DefaultCost)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to update password")
		return
	}
	_, err = h.DB.Exec(`UPDATE users SET password_hash = ?, updated_at = ? WHERE id = ?`, string(newHash), database.NowUTC(), uid)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to update password")
		return
	}
	SuccessMessage(c, "Password updated")
}

func (h *AccountHandler) Settings(c *gin.Context) {
	uid := middleware.GetUserID(c)
	payload := defaultSettings()
	var raw string
	err := h.DB.QueryRow(`SELECT payload_json FROM user_settings WHERE user_id = ?`, uid).Scan(&raw)
	if err == nil && raw != "" {
		_ = json.Unmarshal([]byte(raw), &payload)
	} else if err != nil && err != sql.ErrNoRows {
		Error(c, http.StatusInternalServerError, "Failed to load settings")
		return
	}
	Success(c, payload)
}

func (h *AccountHandler) UpdateSettings(c *gin.Context) {
	uid := middleware.GetUserID(c)
	payload := defaultSettings()
	_ = c.ShouldBindJSON(&payload)
	raw, _ := json.Marshal(payload)
	now := database.NowUTC()
	_, err := h.DB.Exec(`
		INSERT INTO user_settings (user_id, payload_json, updated_at)
		VALUES (?, ?, ?)
		ON CONFLICT(user_id) DO UPDATE SET
			payload_json = excluded.payload_json,
			updated_at = excluded.updated_at`,
		uid, string(raw), now)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to save settings")
		return
	}
	Success(c, payload)
}

func (h *AccountHandler) Notifications(c *gin.Context) {
	uid := middleware.GetUserID(c)
	limit := queryInt(c, "limit", 50)
	if limit < 1 || limit > 200 {
		limit = 50
	}

	where := "n.user_id = ?"
	args := []interface{}{uid}
	if middleware.IsAdmin(c) {
		where = "1=1"
		args = []interface{}{}
	}
	if c.Query("unread_only") == "true" {
		where += " AND n.is_read = 0"
	}
	args = append(args, limit)

	rows, err := h.DB.Query(`
		SELECT n.id, n.title, n.body, n.is_read, n.created_at,
		       e.event_type, e.vehicle_id, v.vehicle_name, v.plate_number
		FROM notifications n
		LEFT JOIN aps_events e ON CAST(e.id AS TEXT) = n.title
		LEFT JOIN vehicles v ON v.id = e.vehicle_id
		WHERE `+where+`
		ORDER BY n.id DESC LIMIT ?`, args...)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load notifications")
		return
	}
	defer rows.Close()

	data := []map[string]interface{}{}
	for rows.Next() {
		var id, isRead int
		var title, body, created string
		var eventType, vehicleName, plate sql.NullString
		var vehicleID sql.NullInt64
		_ = rows.Scan(&id, &title, &body, &isRead, &created, &eventType, &vehicleID, &vehicleName, &plate)
		item := map[string]interface{}{
			"id":         id,
			"title":      title,
			"message":    body,
			"type":       firstNonEmpty(eventType.String, title),
			"is_read":    isRead == 1,
			"created_at": created,
		}
		if vehicleID.Valid {
			item["vehicle_id"] = int(vehicleID.Int64)
		}
		if vehicleName.Valid {
			item["vehicle_name"] = vehicleName.String
		}
		if plate.Valid {
			item["plate_number"] = plate.String
		}
		data = append(data, item)
	}
	Success(c, data)
}

func (h *AccountHandler) MarkNotificationRead(c *gin.Context) {
	id := c.Param("id")
	uid := middleware.GetUserID(c)
	query := `UPDATE notifications SET is_read = 1 WHERE id = ? AND user_id = ?`
	args := []interface{}{id, uid}
	if middleware.IsAdmin(c) {
		query = `UPDATE notifications SET is_read = 1 WHERE id = ?`
		args = []interface{}{id}
	}
	_, _ = h.DB.Exec(query, args...)
	SuccessMessage(c, "Notification marked read")
}

func (h *AccountHandler) UnreadNotificationCount(c *gin.Context) {
	uid := middleware.GetUserID(c)
	var count int
	if middleware.IsAdmin(c) {
		_ = h.DB.QueryRow(`SELECT COUNT(*) FROM notifications WHERE is_read = 0`).Scan(&count)
	} else {
		_ = h.DB.QueryRow(`SELECT COUNT(*) FROM notifications WHERE user_id = ? AND is_read = 0`, uid).Scan(&count)
	}
	Success(c, gin.H{"count": count})
}

func defaultSettings() map[string]interface{} {
	return map[string]interface{}{
		"speed_limit":        120,
		"overspeed_limit":    120,
		"acceleration_limit": 2,
		"activation_limit":   120,
	}
}
