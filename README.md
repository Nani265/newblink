# Sapience Fleet Platform (newblink)

Monorepo with:

| Path | Description |
|------|-------------|
| `copilot_app_frontend/` | Flutter web dashboard (existing UI) |
| `backend/` | Go + SQLite REST API, WebSockets, WebRTC signaling |

## Quick start - one command

From the repo root (`c:\src\newblink`):

**Windows (PowerShell):**
```powershell
.\dev.ps1
```

Or double-click / cmd:
```cmd
dev.cmd
```

**macOS / Linux:**
```bash
chmod +x dev.sh
./dev.sh
```

**Optional (Node.js):**
```bash
npm install
npm run dev
```

This starts the Go API on **:8081** and Flutter web on **:8080** in the same terminal. Press `q` in the Flutter process or close the terminal to stop both.

| Service | URL |
|---------|-----|
| API | http://localhost:8081/api |
| Dashboard | http://localhost:8080 |
| Phone camera | http://localhost:8081/stream?room=default |

### Internet mode - free tunnel

From the repo root:

```powershell
.\dev.ps1 -Internet
```

This starts:

| Service | URL |
|---------|-----|
| Backend/API tunnel | printed as `API:` |
| Dashboard | printed as `Open dashboard:` |
| Phone sender page | printed as `Phone sender:` |

Keep that terminal open. The free Cloudflare tunnel URLs change every run, so always use the fresh `Phone sender` link printed by the script.

### VS Code

Use the **Full stack** compound launch, or run `.\dev.ps1` in the integrated terminal.

### Run separately

**Backend only:** `cd backend && go run .`  
**Frontend only:** `cd copilot_app_frontend && flutter run -d chrome --web-port=8080 --dart-define=API_URL=http://localhost:8081/api`

### 3. Login (seeded on first run)

| Role | Email | Default password (override via `.env`) |
|------|-------|----------------------------------------|
| Admin | `admin@sapience.com` | `admin123` |
| Fleet | `fleet@sapience.com` | `fleet123` |

Set `ADMIN_PASSWORD` / `FLEET_PASSWORD` in `backend/.env` to match your existing credentials without changing usernames.

## Live WebRTC over the internet

Free local testing: run `.\dev.ps1 -Internet`, open the printed dashboard URL, then open the printed phone sender URL on the phone.

Production setup:

1. Deploy backend on HTTPS, for example `https://api.yourdomain.com`.
2. Open phone: `https://api.yourdomain.com/stream?room=default`
3. Log into dashboard, then APS Feed, then **Live** mode shows the stream.
4. Configure `STUN_SERVERS` and **TURN** in `.env` for restrictive NAT/mobile networks.

See `backend/README.md` for API list, signaling flow, and deployment details.
