package routes

import (
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/sapience/newblink-backend/config"
	"github.com/sapience/newblink-backend/database"
	"github.com/sapience/newblink-backend/handlers"
	"github.com/sapience/newblink-backend/middleware"
	"github.com/sapience/newblink-backend/webrtc"
	ws "github.com/sapience/newblink-backend/websocket"
)

// Setup registers all HTTP routes.
func Setup(r *gin.Engine, cfg *config.Config, db *database.DB, wsHub *ws.Hub, rtcHub *webrtc.Hub, live *handlers.LiveDataHandler) {
	r.Use(middleware.CORS(cfg))
	r.Use(gin.Recovery())
	r.Static("/static", "./static")
	r.Static("/uploads", cfg.UploadDir)
	registerDashboardRoutes(r)
	r.StaticFile("/stream", "./static/stream-sender.html")
	r.StaticFile("/stream-sender", "./static/stream-sender.html")
	r.StaticFile("/stream-viewer", "./static/stream-viewer.html")

	authH := &handlers.AuthHandler{DB: db, Cfg: cfg}
	vehicleH := &handlers.VehicleHandler{DB: db}
	driverH := &handlers.DriverHandler{DB: db}
	dashH := &handlers.DashboardHandler{DB: db}
	fleetH := &handlers.FleetHandler{DB: db}
	liveLocationH := handlers.NewLiveLocationHandler(db)
	deviceH := &handlers.DeviceHandler{DB: db}
	accountH := &handlers.AccountHandler{DB: db}
	reportH := &handlers.ReportHandler{DB: db}
	uploadH := &handlers.UploadHandler{Cfg: cfg}
	opsH := &handlers.OperationsHandler{DB: db}

	api := r.Group("/api")
	{
		// Public auth
		api.POST("/auth/login", authH.Login)
		api.POST("/auth/signup", authH.Signup)
		api.POST("/auth/logout", authH.Logout)
		api.POST("/auth/forgot-password", authH.ForgotPassword)
		api.POST("/auth/reset-password", authH.ResetPassword)

		// WebRTC (phone page may be unauthenticated; room id is the secret)
		api.GET("/webrtc/ice", rtcHub.ICEConfig)
		api.GET("/webrtc/rooms/:room/status", rtcHub.RoomStatus)
		api.GET("/webrtc/signaling", rtcHub.HandleSignaling)
		api.POST("/live-location/update", liveLocationH.Update)

		// Live data (partially public for ingest from devices)
		liveGroup := api.Group("/live-data")
		{
			liveGroup.GET("/stats", live.Stats)
			liveGroup.GET("/recent", live.Recent)
			liveGroup.GET("/ws", live.WebSocket)
			liveGroup.POST("/ingest", live.Ingest)
			liveGroup.POST("/simulate/start", live.SimulateStart)
			liveGroup.POST("/simulate/stop", live.SimulateStop)
			liveGroup.POST("/clear", live.Clear)
		}

		protected := api.Group("")
		protected.Use(middleware.AuthRequired(cfg))
		{
			protected.GET("/auth/me", authH.Me)
			protected.GET("/profile", accountH.Profile)
			protected.PUT("/profile", accountH.UpdateProfile)
			protected.PUT("/profile/password", accountH.ChangePassword)
			protected.GET("/settings", accountH.Settings)
			protected.PUT("/settings", accountH.UpdateSettings)
			protected.GET("/notifications", accountH.Notifications)
			protected.GET("/notifications/unread-count", accountH.UnreadNotificationCount)
			protected.PUT("/notifications/:id/read", accountH.MarkNotificationRead)

			// Dashboard (unwrapped JSON for Flutter dio datasources)
			protected.GET("/admin-dashboard", dashH.AdminDashboard)
			protected.GET("/fleet-dashboard", dashH.FleetDashboard)
			protected.GET("/aps-feed", dashH.ApsFeed)
			protected.GET("/aps-feed/date-summary", dashH.ApsFeedDateSummary)
			protected.GET("/aps-alerts", dashH.ApsAlerts)
			protected.GET("/aps-alerts/:id", dashH.ApsAlerts)

			// Vehicles
			protected.GET("/get-vehicles", vehicleH.GetVehicles)
			protected.GET("/get-vehicle/:id", vehicleH.GetVehicle)
			protected.POST("/create-vehicle", vehicleH.CreateVehicle)
			protected.POST("/edit-vehicle/:id", vehicleH.EditVehicle)
			protected.DELETE("/delete-vehicle/:id", vehicleH.DeleteVehicle)
			protected.GET("/get-track-vehicle/:id", vehicleH.GetTrackVehicle)
			protected.GET("/get-graph-vehicle/:id", vehicleH.GetGraphVehicle)
			protected.GET("/vehicle-live-location/:id", vehicleH.VehicleLiveLocation)
			protected.GET("/live-location/vehicle/:vehicle_id", liveLocationH.GetVehicle)
			protected.GET("/trip-logs/:id", vehicleH.TripLogs)
			protected.GET("/batch-vehicle-status", vehicleH.BatchVehicleStatus)
			protected.POST("/get-route-by-date", vehicleH.GetRouteByDate)
			protected.POST("/assign-vehicle/:id", vehicleH.AssignVehicleToFleetOwner)
			protected.GET("/vehicles/:vehicleId/current-driver", vehicleH.CurrentDriver)
			protected.GET("/vehicle-images/:id", vehicleH.VehicleImages)
			protected.GET("/vehicle-images/:id/date-summary", vehicleH.VehicleImagesDateSummary)
			protected.GET("/trips", reportH.Trips)
			protected.GET("/trip-report/:id", reportH.TripReport)
			protected.POST("/trip-report", reportH.TripReportByDate)

			// Drivers
			protected.GET("/get-drivers", driverH.GetDrivers)
			protected.GET("/get-driver-detail/:id", driverH.GetDriverDetail)
			protected.POST("/create-driver", driverH.CreateDriver)
			protected.POST("/edit-driver/:id", driverH.EditDriver)
			protected.DELETE("/delete-driver/:id", driverH.DeleteDriver)
			protected.POST("/transfer-driver/:id", driverH.TransferDriver)
			protected.GET("/driver-performance/:id", driverH.DriverPerformance)
			protected.GET("/driver-live-status/:id", driverH.DriverLiveStatus)
			protected.GET("/batch-driver-status", driverH.BatchDriverStatus)
			protected.GET("/driver-feed/:id", driverH.DriverFeed)
			protected.GET("/driver-feed/:id/date-summary", driverH.DriverFeedDateSummary)
			protected.GET("/driver-aps-alerts/:id", driverH.DriverApsAlerts)
			protected.GET("/get-all-drivers", driverH.GetAllDrivers)
			protected.GET("/driver-trip-report/:id", reportH.DriverTripReport)
			protected.POST("/driver-trip-report", reportH.DriverTripReportByDate)
			protected.POST("/drivers/:id/register-face", driverH.RegisterFace)
			protected.DELETE("/drivers/:id/face", driverH.DeleteFace)
			protected.GET("/drivers/:id/recognition-logs", driverH.RecognitionLogs)
			protected.GET("/vehicles/:vehicleId/recognition-logs", driverH.VehicleRecognitionLogs)

			protected.POST("/forms", dashH.StoreFormData)

			// Fleets (admin)
			protected.GET("/get-fleets", fleetH.GetFleets)
			protected.POST("/create-fleet-owner", fleetH.CreateFleetOwner)
			protected.POST("/edit-fleet/:id", fleetH.EditFleet)
			protected.DELETE("/delete-fleet/:id", fleetH.DeleteFleet)
			protected.GET("/get-fleet-owners", fleetH.GetFleetOwners)

			protected.GET("/get-device", deviceH.ListDevices)
			protected.GET("/get-devices", deviceH.ListDevices)
			protected.GET("/devices", deviceH.ListDevices)
			protected.POST("/create-device", deviceH.CreateDevice)
			protected.POST("/search-device", deviceH.SearchDevices)
			protected.POST("/assign-device", deviceH.AssignDevice)
			protected.DELETE("/unassign-device/:id", deviceH.UnassignDevice)
			protected.GET("/unassign-device-info/:id", deviceH.UnassignDeviceInfo)
			protected.DELETE("/delete-device/:id", deviceH.DeleteDevice)
			protected.GET("/search-users", deviceH.SearchUsers)

			protected.POST("/upload/vehicle-image", uploadH.VehicleImage)
			protected.POST("/upload/driver-image", uploadH.DriverImage)
			protected.POST("/upload/fleet-image", uploadH.FleetImage)

			protected.GET("/aps-stats", dashH.ApsStats)
			opsH.Register(protected)
		}

		// Vehicle WebSocket for dashboard real-time updates
		api.GET("/ws", wsHub.HandleWS)
	}

	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"status": "ok"})
	})
}

func registerDashboardRoutes(r *gin.Engine) {
	const dashboardDir = "./dashboard"
	const dashboardIndex = "./dashboard/index.html"

	r.GET("/", func(c *gin.Context) {
		if _, err := os.Stat(dashboardIndex); err == nil {
			c.Redirect(http.StatusFound, "/dashboard/")
			return
		}
		c.String(http.StatusOK, "Sapience API")
	})

	r.GET("/dashboard", func(c *gin.Context) {
		c.Redirect(http.StatusFound, "/dashboard/")
	})

	r.GET("/dashboard/*filepath", func(c *gin.Context) {
		if _, err := os.Stat(dashboardIndex); err != nil {
			c.String(http.StatusNotFound, "dashboard build not found")
			return
		}

		clean := filepath.Clean(strings.TrimPrefix(c.Param("filepath"), "/"))
		if clean == "." || clean == string(filepath.Separator) {
			c.File(dashboardIndex)
			return
		}

		fullPath := filepath.Join(dashboardDir, clean)
		baseAbs, baseErr := filepath.Abs(dashboardDir)
		targetAbs, targetErr := filepath.Abs(fullPath)
		if baseErr != nil || targetErr != nil {
			c.String(http.StatusInternalServerError, "dashboard path error")
			return
		}

		if targetAbs == baseAbs || !strings.HasPrefix(targetAbs, baseAbs+string(filepath.Separator)) {
			c.String(http.StatusBadRequest, "invalid dashboard path")
			return
		}

		if info, err := os.Stat(targetAbs); err == nil && !info.IsDir() {
			c.File(targetAbs)
			return
		}
		c.File(dashboardIndex)
	})
}
