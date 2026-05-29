# Sapience Go Backend

Production-oriented REST API with SQLite, JWT auth, vehicle telemetry WebSockets, and WebRTC signaling.

## API endpoints

Base path: `/api`

### Auth
| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/auth/login` | No | Login → JWT |
| POST | `/auth/signup` | No | Register user |
| POST | `/auth/logout` | No | Logout (client clears token) |
| POST | `/auth/forgot-password` | No | Password reset request (stub) |
| POST | `/auth/reset-password` | No | Reset password (stub) |
| GET | `/auth/me` | Yes | Current user |

### Dashboard
| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/admin-dashboard` | Yes | Admin stats (optional `owner_id`, `date_filter`) |
| GET | `/fleet-dashboard` | Yes | Fleet owner stats |
| GET | `/aps-feed` | Yes | APS event images |
| GET | `/aps-feed/date-summary` | Yes | Date histogram |
| GET | `/aps-alerts` | Yes | Alert totals |
| GET | `/aps-alerts/:id` | Yes | Per-vehicle alerts |

### Vehicles
| Method | Path | Description |
|--------|------|-------------|
| GET | `/get-vehicles` | List (paginated) |
| GET | `/get-vehicle/:id` | Detail |
| POST | `/create-vehicle` | Create |
| POST | `/edit-vehicle/:id` | Update |
| DELETE | `/delete-vehicle/:id` | Delete |
| GET | `/get-track-vehicle/:id` | Latest track |
| GET | `/get-graph-vehicle/:id` | Chart data |
| GET | `/vehicle-live-location/:id` | GPS |
| GET | `/trip-logs/:id` | Trip history |
| GET | `/vehicles/:vehicleId/current-driver` | Assigned driver |
| POST | `/get-route-by-date` | Route points |
| GET | `/batch-vehicle-status` | Batch status |

### Drivers
| Method | Path | Description |
|--------|------|-------------|
| GET | `/get-drivers` | List |
| GET | `/get-driver-detail/:id` | Detail |
| POST | `/create-driver` | Create |
| POST | `/edit-driver/:id` | Update |
| DELETE | `/delete-driver/:id` | Delete |
| POST | `/transfer-driver/:id` | Change owner |
| GET | `/driver-performance/:id` | Performance |
| GET | `/driver-live-status/:id` | Live status |
| GET | `/batch-driver-status` | Batch status |
| GET | `/driver-feed/:id` | Feed images |

### Live GPS / telemetry
| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/live-data/stats` | No | Aggregates |
| GET | `/live-data/recent` | No | Recent points |
| GET | `/live-data/ws` | No | WebSocket stream |
| POST | `/live-data/ingest` | No | Store GPS point |
| POST | `/live-data/simulate/start` | No | Demo simulator |
| POST | `/live-data/simulate/stop` | No | Stop simulator |
| POST | `/live-data/clear` | No | Clear table |

### Real-time vehicle WebSocket
| Path | Description |
|------|-------------|
| `GET /api/ws?token={jwt}` | Dashboard vehicle updates (location, alerts) |

### WebRTC signaling
| Method | Path | Description |
|--------|------|-------------|
| GET | `/webrtc/ice` | STUN/TURN ICE servers JSON |
| GET | `/webrtc/signaling?room=&role=` | WebSocket signaling |
| GET | `/webrtc/rooms/:room/status` | Sender online check |

### Static pages
| URL | Role |
|-----|------|
| `/stream` | Phone camera sender (supports `?vehicle=<id>` to stream into vehicle-specific rooms) |
| `/static/stream-viewer.html` | Embedded dashboard viewer |

### Stubs
Manufacturing, installation, OTA, pi-control, team, barcode, and related routes return empty `success: true` payloads so optional UI modules do not crash. Extend handlers in `handlers/stubs.go` as needed.

## WebRTC signaling flow

```mermaid
sequenceDiagram
    participant Phone as Phone (sender)
    participant API as Go signaling WS
    participant Dash as Dashboard (viewer)

    Phone->>API: WS connect role=sender room=default
    Dash->>API: WS connect role=viewer room=default
    Phone->>API: join + offer (SDP)
    API->>Dash: forward offer
    Dash->>API: answer (SDP)
    API->>Phone: forward answer
    Phone->>API: ICE candidates
    API->>Dash: ICE candidates
    Dash->>API: ICE candidates
    API->>Phone: ICE candidates
    Note over Phone,Dash: Media flows peer-to-peer (STUN/TURN)
```

1. Both sides fetch `GET /api/webrtc/ice` for STUN/TURN config.
2. Phone opens `/stream?vehicle=123` or `/stream?room=vehicle-123`, captures camera, sends **offer**.
3. Dashboard (APS Feed → Live) embeds viewer with `room=vehicle-123`; sends **answer**.
4. ICE candidates exchanged via signaling server.
5. Video plays in the viewer iframe; status overlay: Connecting / Live / Disconnected / Stream Offline.

## STUN / TURN configuration

```env
STUN_SERVERS=stun:stun.l.google.com:19302,stun:stun1.l.google.com:19302
TURN_SERVER=turn:turn.yourdomain.com:3478
TURN_USERNAME=user
TURN_PASSWORD=secret
```

- **STUN** helps peers discover public addresses (works on many networks).
- **TURN** relays media when direct P2P fails (required for production mobile/carrier NAT).
- Use [coturn](https://github.com/coturn/coturn) or a managed TURN service.
- Serve API and frontend over **HTTPS**; use `wss://` for signaling in production.

## Deployment (internet WebRTC)

1. Build: `go build -o sapience-api .`
2. Set `PUBLIC_BASE_URL=https://api.yourdomain.com`, `JWT_SECRET`, `CORS_ORIGINS=https://dashboard.yourdomain.com`
3. Reverse proxy (nginx/Caddy) with TLS:
   - `/api` → backend `:8081`
   - WebSocket upgrade headers for `/api/ws` and `/api/webrtc/signaling`
4. Open firewall for TURN UDP/TCP ports if self-hosting coturn.
5. Phone URL: `https://api.yourdomain.com/stream?room=default`

## Testing checklist

1. **Admin login** — `admin@sapience.com` → admin shell, fleets page.
2. **Fleet login** — `fleet@sapience.com` → fleet dashboard only own data.
3. **Vehicles** — create/edit/delete; refresh browser; data persists in SQLite.
4. **Drivers** — same CRUD persistence test.
5. **Dashboard** — stats reflect DB counts.
6. **Live data** — POST `/api/live-data/ingest` or simulate; map/WS updates.
7. **WebRTC** — phone on `/stream`, dashboard APS Feed → Live shows video.

## VS Code

Use `.vscode/launch.json` (optional):

- **Go: Launch backend** — `program: ${workspaceFolder}/backend`
- **Flutter** — `cwd: copilot_app_frontend`, args with `API_URL`
