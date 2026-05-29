package webrtc

import (
	"encoding/json"
	"log"
	"net/http"
	"sync"

	"github.com/gin-gonic/gin"
	"github.com/gorilla/websocket"
	"github.com/sapience/newblink-backend/config"
)

var upgrader = websocket.Upgrader{CheckOrigin: func(r *http.Request) bool { return true }}

// SignalMessage is exchanged between phone sender and dashboard viewer.
type SignalMessage struct {
	Type      string          `json:"type"` // join, offer, answer, ice-candidate, leave
	Room      string          `json:"room"`
	Role      string          `json:"role"` // sender | viewer
	SDP       json.RawMessage `json:"sdp,omitempty"`
	Candidate json.RawMessage `json:"candidate,omitempty"`
	From      string          `json:"from,omitempty"`
}

// Room holds peers in a streaming session.
type Room struct {
	mu      sync.RWMutex
	sender  *Peer
	viewers map[*Peer]struct{}
}

// Peer is a WebSocket client in a room.
type Peer struct {
	conn *websocket.Conn
	role string
	room string
}

// Hub manages WebRTC signaling rooms.
type Hub struct {
	cfg   *config.Config
	mu    sync.RWMutex
	rooms map[string]*Room
}

// NewHub creates signaling hub.
func NewHub(cfg *config.Config) *Hub {
	return &Hub{cfg: cfg, rooms: make(map[string]*Room)}
}

func (h *Hub) getRoom(id string) *Room {
	h.mu.Lock()
	defer h.mu.Unlock()
	if r, ok := h.rooms[id]; ok {
		return r
	}
	r := &Room{viewers: make(map[*Peer]struct{})}
	h.rooms[id] = r
	return r
}

// ICEConfig returns STUN/TURN servers for clients.
func (h *Hub) ICEConfig(c *gin.Context) {
	servers := []map[string]interface{}{}
	for _, stun := range h.cfg.STUNServers {
		stun = trim(stun)
		if stun != "" {
			servers = append(servers, map[string]interface{}{"urls": stun})
		}
	}
	for _, turn := range h.cfg.TURNServers {
		turn = trim(turn)
		if turn == "" {
			continue
		}
		entry := map[string]interface{}{"urls": turn}
		if h.cfg.TURNUsername != "" {
			entry["username"] = h.cfg.TURNUsername
			entry["credential"] = h.cfg.TURNPassword
		}
		servers = append(servers, entry)
	}
	c.JSON(http.StatusOK, gin.H{"iceServers": servers})
}

func trim(s string) string {
	for len(s) > 0 && (s[0] == ' ' || s[0] == '\t') {
		s = s[1:]
	}
	for len(s) > 0 && (s[len(s)-1] == ' ' || s[len(s)-1] == '\t') {
		s = s[:len(s)-1]
	}
	return s
}

// HandleSignaling upgrades WebSocket at /api/webrtc/signaling.
func (h *Hub) HandleSignaling(c *gin.Context) {
	roomID := c.Query("room")
	if roomID == "" {
		roomID = "default"
	}
	role := c.Query("role")
	if role == "" {
		role = "viewer"
	}

	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		return
	}
	peer := &Peer{conn: conn, role: role, room: roomID}
	room := h.getRoom(roomID)

	if role == "sender" {
		room.mu.Lock()
		if room.sender != nil {
			_ = room.sender.conn.Close()
		}
		room.sender = peer
		room.mu.Unlock()
		log.Printf("webrtc: sender joined room %s", roomID)
	} else {
		room.mu.Lock()
		room.viewers[peer] = struct{}{}
		room.mu.Unlock()
		log.Printf("webrtc: viewer joined room %s", roomID)
	}

	defer func() {
		room.mu.Lock()
		if role == "sender" && room.sender == peer {
			room.sender = nil
		} else {
			delete(room.viewers, peer)
		}
		room.mu.Unlock()
		_ = conn.Close()
	}()

	for {
		_, data, err := conn.ReadMessage()
		if err != nil {
			break
		}
		var msg SignalMessage
		if err := json.Unmarshal(data, &msg); err != nil {
			continue
		}
		msg.Room = roomID
		h.relay(room, peer, &msg, data)
	}
}

func (h *Hub) relay(room *Room, from *Peer, msg *SignalMessage, raw []byte) {
	room.mu.RLock()
	defer room.mu.RUnlock()

	switch msg.Type {
	case "offer":
		// sender -> all viewers
		for v := range room.viewers {
			_ = v.conn.WriteMessage(websocket.TextMessage, raw)
		}
	case "answer", "ice-candidate":
		if from.role == "viewer" && room.sender != nil {
			_ = room.sender.conn.WriteMessage(websocket.TextMessage, raw)
		} else {
			for v := range room.viewers {
				if v != from {
					_ = v.conn.WriteMessage(websocket.TextMessage, raw)
				}
			}
		}
	case "join":
		if from.role == "sender" {
			notify := []byte(`{"type":"sender-ready","room":"` + msg.Room + `"}`)
			for v := range room.viewers {
				_ = v.conn.WriteMessage(websocket.TextMessage, notify)
			}
			if len(room.viewers) > 0 {
				viewerReady := []byte(`{"type":"viewer-ready","room":"` + msg.Room + `"}`)
				_ = from.conn.WriteMessage(websocket.TextMessage, viewerReady)
			}
		} else if room.sender != nil {
			senderReady := []byte(`{"type":"sender-ready","room":"` + msg.Room + `"}`)
			viewerReady := []byte(`{"type":"viewer-ready","room":"` + msg.Room + `"}`)
			_ = from.conn.WriteMessage(websocket.TextMessage, senderReady)
			_ = room.sender.conn.WriteMessage(websocket.TextMessage, viewerReady)
		}
	}
}

// RoomStatus returns whether a sender is connected.
func (h *Hub) RoomStatus(c *gin.Context) {
	roomID := c.Param("room")
	if roomID == "" {
		roomID = "default"
	}
	h.mu.RLock()
	room, ok := h.rooms[roomID]
	h.mu.RUnlock()
	online := false
	if ok {
		room.mu.RLock()
		online = room.sender != nil
		room.mu.RUnlock()
	}
	c.JSON(http.StatusOK, gin.H{
		"room": roomID, "sender_online": online,
	})
}
