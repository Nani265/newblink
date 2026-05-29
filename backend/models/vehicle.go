package models

import (
	"database/sql"
	"fmt"
	"time"

	"github.com/sapience/newblink-backend/database"
)

// Vehicle entity.
type Vehicle struct {
	ID                int       `json:"id"`
	VehicleCode       string    `json:"vehicle_code"`
	VehicleName       string    `json:"vehicle_name"`
	PlateNumber       string    `json:"plate_number"`
	VehicleImage      string    `json:"vehicle_image"`
	DeviceID          *int      `json:"device_id"`
	AssignDeviceID    *int      `json:"assign_device_id"`
	OwnerID           *int      `json:"owner_id"`
	FleetID           *int      `json:"fleet_id"`
	SleepingCount     int       `json:"sleeping_count"`
	EcSleepingCount   int       `json:"ec_sleeping_count"`
	YawningCount      int       `json:"yawning_count"`
	OverSpeedingCount int       `json:"over_speeding_count"`
	NoFaceCount       int       `json:"no_face_count"`
	IsActive          int       `json:"is_active"`
	TotalKilometers   float64   `json:"total_kilometers"`
	ApsScore          float64   `json:"aps_score"`
	LastCall          *string   `json:"last_call"`
	CreatedAt         time.Time `json:"created_at"`
	UpdatedAt         time.Time `json:"updated_at"`
}

func (v *Vehicle) ToJSON() map[string]interface{} {
	m := map[string]interface{}{
		"id":                  v.ID,
		"vehicle_code":        v.VehicleCode,
		"vehicle_name":        v.VehicleName,
		"plate_number":        v.PlateNumber,
		"vehicle_image":       v.VehicleImage,
		"device_id":           v.DeviceID,
		"assign_device_id":    v.AssignDeviceID,
		"owner_id":            v.OwnerID,
		"fleet_id":            v.FleetID,
		"sleeping_count":      v.SleepingCount,
		"ec_sleeping_count":   v.EcSleepingCount,
		"yawning_count":       v.YawningCount,
		"over_speeding_count": v.OverSpeedingCount,
		"no_face_count":       v.NoFaceCount,
		"is_active":           v.IsActive,
		"total_kilometers":    v.TotalKilometers,
		"aps_score":           v.ApsScore,
		"created_at":          v.CreatedAt.Format(time.RFC3339),
		"updated_at":          v.UpdatedAt.Format(time.RFC3339),
	}
	if v.LastCall != nil {
		m["last_call"] = *v.LastCall
	}
	return m
}

func scanVehicle(scanner interface {
	Scan(dest ...interface{}) error
}) (*Vehicle, error) {
	v := &Vehicle{}
	var deviceID, assignID, ownerID, fleetID sql.NullInt64
	var lastCall sql.NullString
	var created, updated string
	err := scanner.Scan(
		&v.ID, &v.VehicleCode, &v.VehicleName, &v.PlateNumber, &v.VehicleImage,
		&deviceID, &assignID, &ownerID, &fleetID,
		&v.SleepingCount, &v.EcSleepingCount, &v.YawningCount, &v.OverSpeedingCount, &v.NoFaceCount,
		&v.IsActive, &v.TotalKilometers, &v.ApsScore, &lastCall, &created, &updated,
	)
	if err != nil {
		return nil, err
	}
	if deviceID.Valid {
		i := int(deviceID.Int64)
		v.DeviceID = &i
	}
	if assignID.Valid {
		i := int(assignID.Int64)
		v.AssignDeviceID = &i
	}
	if ownerID.Valid {
		i := int(ownerID.Int64)
		v.OwnerID = &i
	}
	if fleetID.Valid {
		i := int(fleetID.Int64)
		v.FleetID = &i
	}
	if lastCall.Valid {
		v.LastCall = &lastCall.String
	}
	v.CreatedAt, _ = time.Parse(time.RFC3339, created)
	v.UpdatedAt, _ = time.Parse(time.RFC3339, updated)
	return v, nil
}

const vehicleCols = `id, vehicle_code, vehicle_name, plate_number, vehicle_image,
	device_id, assign_device_id, owner_id, fleet_id,
	sleeping_count, ec_sleeping_count, yawning_count, over_speeding_count, no_face_count,
	is_active, total_kilometers, aps_score, last_call, created_at, updated_at`

// ListVehicles returns vehicles filtered by owner for fleet users.
func ListVehicles(db *database.DB, ownerID *int, page, limit int) ([]*Vehicle, int, error) {
	where := "1=1"
	args := []interface{}{}
	if ownerID != nil {
		where = "owner_id = ?"
		args = append(args, *ownerID)
	}
	var total int
	if err := db.QueryRow(`SELECT COUNT(*) FROM vehicles WHERE `+where, args...).Scan(&total); err != nil {
		return nil, 0, err
	}
	offset := (page - 1) * limit
	args = append(args, limit, offset)
	rows, err := db.Query(`SELECT `+vehicleCols+` FROM vehicles WHERE `+where+` ORDER BY id ASC LIMIT ? OFFSET ?`, args...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()
	var list []*Vehicle
	for rows.Next() {
		v, err := scanVehicle(rows)
		if err != nil {
			return nil, 0, err
		}
		list = append(list, v)
	}
	return list, total, nil
}

// GetVehicleByID loads one vehicle.
func GetVehicleByID(db *database.DB, id int) (*Vehicle, error) {
	row := db.QueryRow(`SELECT `+vehicleCols+` FROM vehicles WHERE id = ?`, id)
	return scanVehicle(row)
}

// CreateVehicle inserts a new vehicle.
func CreateVehicle(db *database.DB, v *Vehicle) error {
	now := database.NowUTC()
	code := fmt.Sprintf("%s-%02d", time.Now().Format("200601"), v.ID)
	if v.VehicleCode == "" {
		v.VehicleCode = code
	}
	res, err := db.Exec(`
		INSERT INTO vehicles (vehicle_code, vehicle_name, plate_number, vehicle_image, device_id, owner_id, fleet_id, is_active, created_at, updated_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		v.VehicleCode, v.VehicleName, v.PlateNumber, v.VehicleImage, v.DeviceID, v.OwnerID, v.FleetID, v.IsActive, now, now,
	)
	if err != nil {
		return err
	}
	id, _ := res.LastInsertId()
	v.ID = int(id)
	v.CreatedAt, _ = time.Parse(time.RFC3339, now)
	v.UpdatedAt = v.CreatedAt
	return nil
}

// UpdateVehicle updates fields.
func UpdateVehicle(db *database.DB, id int, name, plate, image string, deviceID *int, isActive *int) error {
	now := database.NowUTC()
	_, err := db.Exec(`
		UPDATE vehicles SET vehicle_name=?, plate_number=?, vehicle_image=?, device_id=COALESCE(?, device_id),
		is_active=COALESCE(?, is_active), updated_at=? WHERE id=?`,
		name, plate, image, deviceID, isActive, now, id,
	)
	return err
}

// DeleteVehicle removes a vehicle.
func DeleteVehicle(db *database.DB, id int) error {
	_, err := db.Exec(`DELETE FROM vehicles WHERE id = ?`, id)
	return err
}
