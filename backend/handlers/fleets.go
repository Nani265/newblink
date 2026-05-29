package handlers

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/database"
	"golang.org/x/crypto/bcrypt"
)

// FleetHandler manages fleet owner accounts.
type FleetHandler struct {
	DB *database.DB
}

// GetFleets lists fleet_owner users with stats.
func (h *FleetHandler) GetFleets(c *gin.Context) {
	rows, err := h.DB.Query(`
		SELECT u.id, u.name, u.last_name, u.email, u.phone, u.fleet_image,
		       COALESCE(NULLIF(u.fleet_name, ''), u.name) AS display_name,
		       u.status,
		       (SELECT COUNT(*) FROM vehicles v WHERE v.owner_id = u.id),
		       (SELECT COUNT(*) FROM drivers d WHERE d.owner_id = u.id),
		       COALESCE((SELECT AVG(v.aps_score) FROM vehicles v WHERE v.owner_id = u.id), 5),
		       COALESCE((SELECT SUM(v.total_kilometers) FROM vehicles v WHERE v.owner_id = u.id), 0)
		FROM users u
		WHERE u.role = 'fleet_owner'
		ORDER BY u.id ASC`)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to load fleets")
		return
	}
	defer rows.Close()

	var list []map[string]interface{}
	for rows.Next() {
		var id, status, vehicleCount, driverCount int
		var name, lastName, email, phone, fleetImage, displayName string
		var apsScore, totalKm float64
		_ = rows.Scan(&id, &name, &lastName, &email, &phone, &fleetImage, &displayName, &status,
			&vehicleCount, &driverCount, &apsScore, &totalKm)
		list = append(list, map[string]interface{}{
			"id":                id,
			"name":              displayName,
			"first_name":        name,
			"last_name":         lastName,
			"email":             email,
			"phone":             phone,
			"image":             fleetImage,
			"logo":              fleetImage,
			"status":            status,
			"vehicle_count":     vehicleCount,
			"driver_count":      driverCount,
			"aps_score":         apsScore,
			"total_kilometers":  totalKm,
		})
	}
	if list == nil {
		list = []map[string]interface{}{}
	}
	Success(c, list)
}

// CreateFleetOwner creates a fleet_owner user (admin).
func (h *FleetHandler) CreateFleetOwner(c *gin.Context) {
	var req struct {
		FirstName string `json:"first_name"`
		LastName  string `json:"last_name"`
		Email     string `json:"email" binding:"required,email"`
		Password  string `json:"password" binding:"required,min=6"`
		FleetName string `json:"fleet_name"`
		Phone     string `json:"phone"`
		Image     string `json:"image"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid request")
		return
	}
	hash, err := bcrypt.GenerateFromPassword([]byte(req.Password), bcrypt.DefaultCost)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Failed to create fleet")
		return
	}
	now := database.NowUTC()
	fleetName := req.FleetName
	if fleetName == "" {
		fleetName = req.FirstName + " Fleet"
	}
	res, err := h.DB.Exec(`
		INSERT INTO users (name, last_name, email, password_hash, phone, fleet_image, fleet_name, role, status, created_at, updated_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, 'fleet_owner', 1, ?, ?)`,
		req.FirstName, req.LastName, req.Email, string(hash), req.Phone, req.Image, fleetName, now, now,
	)
	if err != nil {
		Error(c, http.StatusConflict, "Email already exists")
		return
	}
	id, _ := res.LastInsertId()
	Success(c, gin.H{"id": id, "fleet_name": fleetName, "email": req.Email})
}

// EditFleet updates fleet owner profile.
func (h *FleetHandler) EditFleet(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	var req struct {
		FirstName string `json:"first_name"`
		LastName  string `json:"last_name"`
		Phone     string `json:"phone"`
		FleetName string `json:"fleet_name"`
		Image     string `json:"image"`
		Status    *int   `json:"status"`
	}
	_ = c.ShouldBindJSON(&req)
	now := database.NowUTC()
	_, err := h.DB.Exec(`
		UPDATE users SET name=COALESCE(NULLIF(?,''), name),
		last_name=COALESCE(NULLIF(?,''), last_name),
		phone=COALESCE(NULLIF(?,''), phone),
		fleet_name=COALESCE(NULLIF(?,''), fleet_name),
		fleet_image=COALESCE(NULLIF(?,''), fleet_image),
		status=COALESCE(?, status), updated_at=? WHERE id=? AND role='fleet_owner'`,
		req.FirstName, req.LastName, req.Phone, req.FleetName, req.Image, req.Status, now, id,
	)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Update failed")
		return
	}
	SuccessMessage(c, "Fleet updated")
}

// DeleteFleet removes a fleet owner (and cascades via FK where defined).
func (h *FleetHandler) DeleteFleet(c *gin.Context) {
	id, _ := strconv.Atoi(c.Param("id"))
	if id <= 2 {
		Error(c, http.StatusBadRequest, "Cannot delete default demo accounts")
		return
	}
	_, _ = h.DB.Exec(`DELETE FROM vehicles WHERE owner_id = ?`, id)
	_, _ = h.DB.Exec(`DELETE FROM drivers WHERE owner_id = ?`, id)
	_, err := h.DB.Exec(`DELETE FROM users WHERE id = ? AND role = 'fleet_owner'`, id)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Delete failed")
		return
	}
	SuccessMessage(c, "Fleet deleted")
}

// GetFleetOwners returns fleet owners for dropdowns.
func (h *FleetHandler) GetFleetOwners(c *gin.Context) {
	h.GetFleets(c)
}
