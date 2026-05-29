package handlers

import (
	"net/http"

	"github.com/gin-gonic/gin"
)

// StubHandler returns empty success payloads for extended dashboard features.
type StubHandler struct{}

func emptyList(c *gin.Context) { Success(c, []interface{}{}) }
func emptyObject(c *gin.Context) { Success(c, gin.H{}) }
func okMessage(c *gin.Context) { SuccessMessage(c, "OK") }

// RegisterStubs mounts placeholder routes so optional UI modules do not error.
func RegisterStubs(r *gin.RouterGroup) {
	s := &StubHandler{}
	_ = s

	// Devices
	r.GET("/get-device", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.GET("/get-devices", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.POST("/create-device", okMessage)
	r.POST("/search-device", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.POST("/assign-device", okMessage)
	r.DELETE("/unassign-device/:id", okMessage)
	r.GET("/unassign-device-info/:id", emptyObject)
	r.DELETE("/delete-device/:id", okMessage)
	r.GET("/search-users", func(c *gin.Context) { Success(c, []interface{}{}) })

	// Trips & reports
	r.GET("/trips", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.GET("/trip-report/:id", emptyObject)
	r.POST("/trip-report", emptyObject)
	r.GET("/driver-trip-report/:id", emptyObject)
	r.POST("/driver-trip-report", emptyObject)
	r.GET("/aps-stats", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{
			"summary": gin.H{}, "trends": []interface{}{}, "vehicles": []interface{}{},
		})
	})

	// Notifications
	r.GET("/notifications", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.PUT("/notifications/:id/read", okMessage)
	r.GET("/notifications/unread-count", func(c *gin.Context) { Success(c, gin.H{"count": 0}) })

	// Profile & settings
	r.GET("/profile", emptyObject)
	r.PUT("/profile", okMessage)
	r.PUT("/profile/password", okMessage)
	r.GET("/settings", emptyObject)
	r.PUT("/settings", okMessage)

	// Uploads
	r.POST("/upload/vehicle-image", func(c *gin.Context) { Success(c, gin.H{"url": ""}) })
	r.POST("/upload/driver-image", func(c *gin.Context) { Success(c, gin.H{"url": ""}) })
	r.POST("/upload/fleet-image", func(c *gin.Context) {
		Success(c, gin.H{"url": "/static/placeholder-fleet.png", "image_url": "/static/placeholder-fleet.png"})
	})

	// Team
	r.GET("/team-members", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.POST("/team-members", okMessage)
	r.PUT("/team-members/:id", okMessage)
	r.DELETE("/team-members/:id", okMessage)
	r.POST("/team-members/:id/reset-password", okMessage)

	// Face recognition
	r.GET("/face-recognition/alerts", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.GET("/face-recognition/alerts/unread-count", func(c *gin.Context) { Success(c, gin.H{"count": 0}) })
	r.PUT("/face-recognition/alerts/:id/read", okMessage)
	r.PUT("/face-recognition/alerts/:id/resolve", okMessage)

	// Vehicle images
	r.GET("/vehicle-images/:id", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.GET("/vehicle-images/:id/date-summary", func(c *gin.Context) { Success(c, []interface{}{}) })

	// Pi control & OTA stubs
	pi := r.Group("/pi-control")
	{
		pi.GET("/devices", func(c *gin.Context) { Success(c, []interface{}{}) })
		pi.GET("/devices/:id/status", emptyObject)
		pi.POST("/devices/:id/command", okMessage)
		pi.GET("/mqtt-status", func(c *gin.Context) { Success(c, gin.H{"connected": false}) })
		pi.GET("/devices/:id/response", emptyObject)
		pi.GET("/devices/:id/history", func(c *gin.Context) { Success(c, []interface{}{}) })
		pi.GET("/devices/:id/metrics", emptyObject)
	}
	ota := r.Group("/ota")
	{
		ota.GET("/files", emptyList)
		ota.GET("/stats", func(c *gin.Context) { Success(c, gin.H{}) })
		ota.GET("/deployments", emptyList)
		ota.GET("/all-deployments", emptyList)
		ota.GET("/bundles/latest", emptyObject)
	}

	// Manufacturing / installation / sales
	r.GET("/inventory/stats", func(c *gin.Context) { Success(c, gin.H{}) })
	r.GET("/inventory", func(c *gin.Context) { Success(c, []interface{}{}) })
	r.GET("/manufacturing/batches", emptyList)
	r.GET("/installation/dashboard", func(c *gin.Context) { Success(c, gin.H{}) })
	r.GET("/installation", emptyList)
	r.GET("/orders/pending", emptyList)
	r.GET("/orders/stats", func(c *gin.Context) { Success(c, gin.H{}) })
	r.GET("/orders", emptyList)
	r.GET("/leads", emptyList)

	// Barcode
	r.POST("/barcode/validate", func(c *gin.Context) { Success(c, gin.H{"valid": true}) })
	r.POST("/barcode/scan", emptyObject)
	r.GET("/system/barcode-key", func(c *gin.Context) { Success(c, gin.H{"key": "dev-key"}) })

	// Metrics
	r.GET("/metrics/json", func(c *gin.Context) { Success(c, gin.H{}) })
}
