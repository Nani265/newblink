package models

import (
	"database/sql"
	"time"

	"github.com/sapience/newblink-backend/database"
)

// Driver entity.
type Driver struct {
	ID                     int       `json:"id"`
	OwnerID                *int      `json:"owner_id"`
	FleetID                *int      `json:"fleet_id"`
	OwnerName              string    `json:"owner_name,omitempty"`
	OwnerEmail             string    `json:"owner_email,omitempty"`
	Name                   string    `json:"name"`
	Phone                  string    `json:"phone"`
	LicenceNumber          *string   `json:"licence_number"`
	LicenceImage           *string   `json:"licence_image"`
	Image                  *string   `json:"image"`
	Status                 int       `json:"status"`
	ApsScore               float64   `json:"aps_score"`
	VehicleID              *int      `json:"vehicle_id"`
	FaceRegistrationStatus string    `json:"face_registration_status"`
	CreatedAt              time.Time `json:"created_at"`
	UpdatedAt              time.Time `json:"updated_at"`
}

func (d *Driver) ToJSON() map[string]interface{} {
	m := map[string]interface{}{
		"id":                       d.ID,
		"owner_id":                 d.OwnerID,
		"fleet_id":                 d.FleetID,
		"name":                     d.Name,
		"phone":                    d.Phone,
		"status":                   d.Status,
		"aps_score":                d.ApsScore,
		"face_registration_status": d.FaceRegistrationStatus,
		"created_at":               d.CreatedAt.Format(time.RFC3339),
		"updated_at":               d.UpdatedAt.Format(time.RFC3339),
	}
	if d.OwnerName != "" {
		m["owner_name"] = d.OwnerName
	}
	if d.OwnerEmail != "" {
		m["owner_email"] = d.OwnerEmail
	}
	if d.LicenceNumber != nil {
		m["licence_number"] = *d.LicenceNumber
	}
	if d.LicenceImage != nil {
		m["licence_image"] = *d.LicenceImage
	}
	if d.Image != nil {
		m["image"] = *d.Image
	}
	return m
}

const driverCols = `d.id, d.owner_id, d.fleet_id, d.name, d.phone, d.licence_number, d.licence_image, d.image,
	d.status, d.aps_score, d.vehicle_id, d.face_registration_status, d.created_at, d.updated_at`

func scanDriver(scanner interface{ Scan(dest ...interface{}) error }) (*Driver, error) {
	d := &Driver{}
	var ownerID, fleetID, vehicleID sql.NullInt64
	var licence, licenceImg, image sql.NullString
	var created, updated string
	err := scanner.Scan(
		&d.ID, &ownerID, &fleetID, &d.Name, &d.Phone, &licence, &licenceImg, &image,
		&d.Status, &d.ApsScore, &vehicleID, &d.FaceRegistrationStatus, &created, &updated,
	)
	if err != nil {
		return nil, err
	}
	if ownerID.Valid {
		i := int(ownerID.Int64)
		d.OwnerID = &i
	}
	if fleetID.Valid {
		i := int(fleetID.Int64)
		d.FleetID = &i
	}
	if vehicleID.Valid {
		i := int(vehicleID.Int64)
		d.VehicleID = &i
	}
	if licence.Valid {
		d.LicenceNumber = &licence.String
	}
	if licenceImg.Valid {
		d.LicenceImage = &licenceImg.String
	}
	if image.Valid {
		d.Image = &image.String
	}
	d.CreatedAt, _ = time.Parse(time.RFC3339, created)
	d.UpdatedAt, _ = time.Parse(time.RFC3339, updated)
	return d, nil
}

// ListDrivers returns drivers with optional owner filter.
func ListDrivers(db *database.DB, ownerID *int, page, limit int) ([]*Driver, int, error) {
	where := "1=1"
	args := []interface{}{}
	if ownerID != nil {
		where = "d.owner_id = ?"
		args = append(args, *ownerID)
	}
	var total int
	if err := db.QueryRow(`SELECT COUNT(*) FROM drivers d WHERE `+where, args...).Scan(&total); err != nil {
		return nil, 0, err
	}
	offset := (page - 1) * limit
	args = append(args, limit, offset)
	rows, err := db.Query(`SELECT `+driverCols+` FROM drivers d WHERE `+where+` ORDER BY d.id DESC LIMIT ? OFFSET ?`, args...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()
	var list []*Driver
	for rows.Next() {
		d, err := scanDriver(rows)
		if err != nil {
			return nil, 0, err
		}
		list = append(list, d)
	}
	return list, total, nil
}

// GetDriverByID loads driver.
func GetDriverByID(db *database.DB, id int) (*Driver, error) {
	row := db.QueryRow(`SELECT `+driverCols+` FROM drivers d WHERE d.id = ?`, id)
	return scanDriver(row)
}

// CreateDriver inserts driver.
func CreateDriver(db *database.DB, d *Driver) error {
	now := database.NowUTC()
	res, err := db.Exec(`
		INSERT INTO drivers (owner_id, fleet_id, name, phone, licence_number, licence_image, image, status, created_at, updated_at)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		d.OwnerID, d.FleetID, d.Name, d.Phone, d.LicenceNumber, d.LicenceImage, d.Image, d.Status, now, now,
	)
	if err != nil {
		return err
	}
	id, _ := res.LastInsertId()
	d.ID = int(id)
	d.CreatedAt, _ = time.Parse(time.RFC3339, now)
	d.UpdatedAt = d.CreatedAt
	return nil
}

// UpdateDriver updates driver fields.
func UpdateDriver(db *database.DB, id int, name, phone string, licence *string, image *string) error {
	now := database.NowUTC()
	_, err := db.Exec(`
		UPDATE drivers SET name=?, phone=?, licence_number=COALESCE(?, licence_number),
		image=COALESCE(?, image), updated_at=? WHERE id=?`,
		name, phone, licence, image, now, id,
	)
	return err
}

// DeleteDriver removes driver.
func DeleteDriver(db *database.DB, id int) error {
	_, err := db.Exec(`DELETE FROM drivers WHERE id = ?`, id)
	return err
}
