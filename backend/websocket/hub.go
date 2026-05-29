package websocket

import (
	"encoding/json"
	"log"
	"net/http"
	"sync"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"github.com/gorilla/websocket"
	"github.com/sapience/newblink-backend/config"
	"github.com/sapience/newblink-backend/middleware"
)

var upgrader = websocket.Upgrader{CheckOrigin: func(r *http.Request) bool { return true }}

// Hub broadcasts vehicle updates to authenticated dashboard clients.
type Hub struct {
	cfg     *config.Config
	mu      sync.RWMutex
	clients map[*Client]struct{}
}

// Client is a connected WebSocket peer.
type Client struct {
	conn   *websocket.Conn
	userID int
	role   string
	send   chan []byte
}

// NewHub creates the vehicle update hub.
func NewHub(cfg *config.Config) *Hub {
	return &Hub{cfg: cfg, clients: make(map[*Client]struct{})}
}

// HandleWS upgrades GET /api/ws?token=...
func (h *Hub) HandleWS(c *gin.Context) {
	tokenStr := c.Query("token")
	if tokenStr == "" {
		c.Status(http.StatusUnauthorized)
		return
	}
	claims := &middleware.Claims{}
	token, err := jwt.ParseWithClaims(tokenStr, claims, func(t *jwt.Token) (interface{}, error) {
		return []byte(h.cfg.JWTSecret), nil
	})
	if err != nil || !token.Valid {
		c.Status(http.StatusUnauthorized)
		return
	}

	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		return
	}
	client := &Client{
		conn: conn, userID: claims.UserID, role: claims.Role,
		send: make(chan []byte, 64),
	}
	h.mu.Lock()
	h.clients[client] = struct{}{}
	h.mu.Unlock()

	go client.writePump()
	client.readPump(h)
}

func (c *Client) readPump(h *Hub) {
	defer func() {
		h.mu.Lock()
		delete(h.clients, c)
		h.mu.Unlock()
		_ = c.conn.Close()
	}()
	for {
		if _, _, err := c.conn.ReadMessage(); err != nil {
			break
		}
	}
}

func (c *Client) writePump() {
	for msg := range c.send {
		if err := c.conn.WriteMessage(websocket.TextMessage, msg); err != nil {
			break
		}
	}
}

// Broadcast sends update to all authorized clients.
func (h *Hub) Broadcast(update map[string]interface{}) {
	data, err := json.Marshal(update)
	if err != nil {
		return
	}
	ownerID, _ := update["owner_id"].(float64)
	vehicleID, _ := update["vehicle_id"].(float64)

	h.mu.RLock()
	defer h.mu.RUnlock()
	for client := range h.clients {
		if !h.authorized(client, int(ownerID)) {
			continue
		}
		select {
		case client.send <- data:
		default:
			log.Printf("ws: drop slow client user=%d vehicle=%v", client.userID, vehicleID)
		}
	}
}

func (h *Hub) authorized(c *Client, ownerID int) bool {
	if c.role == "admin" || c.role == "installation" {
		return true
	}
	if ownerID == 0 {
		return false
	}
	return c.userID == ownerID
}

// BroadcastUpdate is called from HTTP handlers after live ingest.
func (h *Hub) BroadcastUpdate(update map[string]interface{}) {
	h.Broadcast(update)
}
