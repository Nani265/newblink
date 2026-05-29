package handlers

import (
	"database/sql"
	"net/http"

	"github.com/gin-gonic/gin"
	"golang.org/x/crypto/bcrypt"
	"github.com/sapience/newblink-backend/config"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/middleware"
	"github.com/sapience/newblink-backend/models"
)

// AuthHandler handles authentication endpoints.
type AuthHandler struct {
	DB  *database.DB
	Cfg *config.Config
}

type loginRequest struct {
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required"`
}

// Login authenticates user and returns JWT.
func (h *AuthHandler) Login(c *gin.Context) {
	var req loginRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid request")
		return
	}
	user, hash, err := models.GetUserByEmail(h.DB, req.Email)
	if err != nil {
		if err == sql.ErrNoRows {
			Error(c, http.StatusUnauthorized, "Invalid credentials")
			return
		}
		Error(c, http.StatusInternalServerError, "Login failed")
		return
	}
	if err := bcrypt.CompareHashAndPassword([]byte(hash), []byte(req.Password)); err != nil {
		Error(c, http.StatusUnauthorized, "Invalid credentials")
		return
	}
	token, expiresIn, err := middleware.IssueToken(h.Cfg, user.ID, user.Email, user.Role)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Token error")
		return
	}
	Success(c, gin.H{
		"user":         user.UserJSON(),
		"access_token": token,
		"token_type":   "bearer",
		"expires_in":   expiresIn,
	})
}

// Logout is a no-op for JWT (client clears token).
func (h *AuthHandler) Logout(c *gin.Context) {
	SuccessMessage(c, "Logged out")
}

// Me returns current user profile.
func (h *AuthHandler) Me(c *gin.Context) {
	uid := middleware.GetUserID(c)
	user, err := models.GetUserByID(h.DB, uid)
	if err != nil {
		Error(c, http.StatusNotFound, "User not found")
		return
	}
	Success(c, user.UserJSON())
}

// Signup creates a new user (admin/fleet registration flows).
func (h *AuthHandler) Signup(c *gin.Context) {
	var req struct {
		FirstName string `json:"first_name"`
		LastName  string `json:"last_name"`
		Name      string `json:"name"`
		Email     string `json:"email" binding:"required,email"`
		Password  string `json:"password" binding:"required,min=6"`
		Role      string `json:"role"`
		FleetName string `json:"fleet_name"`
		Phone     string `json:"phone"`
		Image     string `json:"image"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		Error(c, http.StatusBadRequest, "Invalid request")
		return
	}
	name := req.FirstName
	if name == "" {
		name = req.Name
	}
	role := req.Role
	if role == "" {
		role = "fleet_owner"
	}
	hash, err := bcrypt.GenerateFromPassword([]byte(req.Password), bcrypt.DefaultCost)
	if err != nil {
		Error(c, http.StatusInternalServerError, "Signup failed")
		return
	}
	fleetName := req.FleetName
	if fleetName == "" && role == "fleet_owner" {
		fleetName = name + " Fleet"
	}
	now := database.NowUTC()
	res, err := h.DB.Exec(`
		INSERT INTO users (name, last_name, email, password_hash, phone, fleet_image, fleet_name, role, status, created_at, updated_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)`,
		name, req.LastName, req.Email, string(hash), req.Phone, req.Image, fleetName, role, now, now,
	)
	if err != nil {
		Error(c, http.StatusConflict, "Email already exists")
		return
	}
	id, _ := res.LastInsertId()
	user, _ := models.GetUserByID(h.DB, int(id))
	token, expiresIn, _ := middleware.IssueToken(h.Cfg, int(id), req.Email, role)
	Success(c, gin.H{
		"user":         user.UserJSON(),
		"access_token": token,
		"token_type":   "bearer",
		"expires_in":   expiresIn,
	})
}

// ForgotPassword accepts email (stub — no email sent in local dev).
func (h *AuthHandler) ForgotPassword(c *gin.Context) {
	SuccessMessage(c, "If the email exists, a reset link was sent")
}

// ResetPassword resets password with token (stub).
func (h *AuthHandler) ResetPassword(c *gin.Context) {
	SuccessMessage(c, "Password reset successful")
}
