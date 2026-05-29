package handlers

import (
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/config"
)

// UploadHandler stores uploaded images on local disk.
type UploadHandler struct {
	Cfg *config.Config
}

func (h *UploadHandler) VehicleImage(c *gin.Context) { h.upload(c, "vehicle") }
func (h *UploadHandler) DriverImage(c *gin.Context)  { h.upload(c, "driver") }
func (h *UploadHandler) FleetImage(c *gin.Context)   { h.upload(c, "fleet") }

func (h *UploadHandler) upload(c *gin.Context, kind string) {
	file, err := c.FormFile("image")
	if err != nil {
		file, err = c.FormFile("file")
	}
	if err != nil {
		Error(c, http.StatusBadRequest, "Upload file is required")
		return
	}

	ext := strings.ToLower(filepath.Ext(file.Filename))
	if ext == "" {
		ext = ".bin"
	}
	if !allowedUploadExt(ext) {
		Error(c, http.StatusBadRequest, "Unsupported file type")
		return
	}

	dir := filepath.Join(h.Cfg.UploadDir, kind)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		Error(c, http.StatusInternalServerError, "Failed to prepare upload")
		return
	}
	name := fmt.Sprintf("%s-%d-%s%s", kind, time.Now().UTC().UnixNano(), randomToken(4), ext)
	target := filepath.Join(dir, name)
	if err := c.SaveUploadedFile(file, target); err != nil {
		Error(c, http.StatusInternalServerError, "Failed to save upload")
		return
	}

	url := strings.TrimRight(h.Cfg.PublicBaseURL, "/") + "/uploads/" + kind + "/" + name
	c.JSON(http.StatusOK, gin.H{
		"success":   true,
		"url":       url,
		"image_url": url,
	})
}

func allowedUploadExt(ext string) bool {
	switch ext {
	case ".jpg", ".jpeg", ".png", ".gif", ".webp", ".pdf", ".zip", ".tar", ".gz", ".bin", ".json", ".txt":
		return true
	default:
		return false
	}
}
