package database

import (
	"fmt"
	"log"
	"time"

	"golang.org/x/crypto/bcrypt"
)

// SeedDefaultUsers creates admin and fleet accounts if they do not exist.
func (db *DB) SeedDefaultUsers(adminEmail, adminPassword, fleetEmail, fleetPassword string) error {
	users := []struct {
		email, password, name, lastName, fleetName, role string
	}{
		{adminEmail, adminPassword, "Admin", "User", "", "admin"},
		{fleetEmail, fleetPassword, "Fleet", "Owner", "Sapience Demo Fleet", "fleet_owner"},
	}
	for _, u := range users {
		var count int
		if err := db.QueryRow(`SELECT COUNT(*) FROM users WHERE email = ?`, u.email).Scan(&count); err != nil {
			return err
		}
		if count > 0 {
			if u.role == "fleet_owner" && u.fleetName != "" {
				_, _ = db.Exec(`UPDATE users SET fleet_name = ? WHERE email = ? AND fleet_name = ''`, u.fleetName, u.email)
			}
			continue
		}
		hash, err := bcrypt.GenerateFromPassword([]byte(u.password), bcrypt.DefaultCost)
		if err != nil {
			return err
		}
		now := NowUTC()
		_, err = db.Exec(`
			INSERT INTO users (name, last_name, email, password_hash, fleet_name, role, status, created_at, updated_at)
			VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?)`,
			u.name, u.lastName, u.email, string(hash), u.fleetName, u.role, now, now,
		)
		if err != nil {
			return err
		}
		log.Printf("seeded user: %s (%s)", u.email, u.role)
	}
	return nil
}

// SeedDemoVehicles creates 6 vehicles for the default fleet owner if none exist.
func (db *DB) SeedDemoVehicles(fleetEmail string) error {
	var ownerID int
	err := db.QueryRow(`SELECT id FROM users WHERE email = ? AND role = 'fleet_owner'`, fleetEmail).Scan(&ownerID)
	if err != nil {
		return err
	}

	var vehicleCount int
	if err := db.QueryRow(`SELECT COUNT(*) FROM vehicles WHERE owner_id = ?`, ownerID).Scan(&vehicleCount); err != nil {
		return err
	}
	if vehicleCount >= 6 {
		return nil
	}

	now := NowUTC()
	names := []string{"Bus Alpha", "Bus Beta", "Bus Gamma", "Bus Delta", "Bus Epsilon", "Bus Zeta"}
	plates := []string{"SAP-001", "SAP-002", "SAP-003", "SAP-004", "SAP-005", "SAP-006"}

	for i, name := range names {
		var exists int
		_ = db.QueryRow(`SELECT COUNT(*) FROM vehicles WHERE owner_id = ? AND plate_number = ?`, ownerID, plates[i]).Scan(&exists)
		if exists > 0 {
			continue
		}
		code := time.Now().Format("200601") + fmt.Sprintf("-%02d", i+1)
		_, err := db.Exec(`
			INSERT INTO vehicles (
				vehicle_code, vehicle_name, plate_number, owner_id, is_active,
				total_kilometers, aps_score, sleeping_count, yawning_count, over_speeding_count,
				created_at, updated_at
			) VALUES (?, ?, ?, ?, 1, ?, 4.5, 0, 0, 0, ?, ?)`,
			code, name, plates[i], ownerID, float64(100+i*50), now, now,
		)
		if err != nil {
			return err
		}
		log.Printf("seeded vehicle: %s (%s) for owner %d", name, plates[i], ownerID)
	}
	return nil
}
