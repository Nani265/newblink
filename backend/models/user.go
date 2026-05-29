package models

import (
	"database/sql"
	"time"

	"github.com/sapience/newblink-backend/database"
)

// User represents an authenticated account.
type User struct {
	ID              int        `json:"id"`
	Name            string     `json:"name"`
	LastName        string     `json:"last_name"`
	Email           string     `json:"email"`
	Phone           string     `json:"phone"`
	PhoneCode       string     `json:"phone_code"`
	ProfilePic      string     `json:"profile_pic"`
	FleetImage      string     `json:"fleet_image"`
	Role            string     `json:"role"`
	Status          int        `json:"status"`
	IsAPI           bool       `json:"is_api"`
	APIURL          string     `json:"api_url"`
	Interval        int        `json:"interval"`
	EmailVerifiedAt *time.Time `json:"email_verified_at"`
	CreatedAt       time.Time  `json:"created_at"`
	UpdatedAt       time.Time  `json:"updated_at"`
}

// UserJSON returns API-safe user map (no password).
func (u *User) UserJSON() map[string]interface{} {
	m := map[string]interface{}{
		"id":         u.ID,
		"name":       u.Name,
		"last_name":  u.LastName,
		"email":      u.Email,
		"phone":      u.Phone,
		"phone_code": u.PhoneCode,
		"profile_pic": u.ProfilePic,
		"fleet_image": u.FleetImage,
		"role":       u.Role,
		"status":     u.Status,
		"is_api":     u.IsAPI,
		"api_url":    u.APIURL,
		"interval":   u.Interval,
		"created_at": u.CreatedAt.Format(time.RFC3339),
		"updated_at": u.UpdatedAt.Format(time.RFC3339),
	}
	if u.EmailVerifiedAt != nil {
		m["email_verified_at"] = u.EmailVerifiedAt.Format(time.RFC3339)
	}
	return m
}

// ScanUser reads a user row.
func ScanUser(row *sql.Row) (*User, error) {
	u := &User{}
	var verified sql.NullString
	var created, updated string
	err := row.Scan(
		&u.ID, &u.Name, &u.LastName, &u.Email, &u.Phone, &u.PhoneCode,
		&u.ProfilePic, &u.FleetImage, &u.Role, &u.Status, &u.IsAPI, &u.APIURL, &u.Interval,
		&verified, &created, &updated,
	)
	if err != nil {
		return nil, err
	}
	u.CreatedAt, _ = time.Parse(time.RFC3339, created)
	u.UpdatedAt, _ = time.Parse(time.RFC3339, updated)
	if verified.Valid {
		t, _ := time.Parse(time.RFC3339, verified.String)
		u.EmailVerifiedAt = &t
	}
	return u, nil
}

// GetUserByEmail loads user including password hash.
func GetUserByEmail(db *database.DB, email string) (*User, string, error) {
	row := db.QueryRow(`
		SELECT id, name, last_name, email, phone, phone_code, profile_pic, fleet_image,
		       role, status, is_api, api_url, interval_sec, email_verified_at, created_at, updated_at,
		       password_hash
		FROM users WHERE email = ?`, email)
	u := &User{}
	var verified sql.NullString
	var created, updated, hash string
	var isAPI int
	err := row.Scan(
		&u.ID, &u.Name, &u.LastName, &u.Email, &u.Phone, &u.PhoneCode,
		&u.ProfilePic, &u.FleetImage, &u.Role, &u.Status, &isAPI, &u.APIURL, &u.Interval,
		&verified, &created, &updated, &hash,
	)
	if err != nil {
		return nil, "", err
	}
	u.IsAPI = isAPI == 1
	u.CreatedAt, _ = time.Parse(time.RFC3339, created)
	u.UpdatedAt, _ = time.Parse(time.RFC3339, updated)
	if verified.Valid {
		t, _ := time.Parse(time.RFC3339, verified.String)
		u.EmailVerifiedAt = &t
	}
	return u, hash, nil
}

// GetUserByID loads user by primary key.
func GetUserByID(db *database.DB, id int) (*User, error) {
	row := db.QueryRow(`
		SELECT id, name, last_name, email, phone, phone_code, profile_pic, fleet_image,
		       role, status, is_api, api_url, interval_sec, email_verified_at, created_at, updated_at
		FROM users WHERE id = ?`, id)
	return ScanUser(row)
}
