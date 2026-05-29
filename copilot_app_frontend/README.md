# Sapience Dashboard

A modern Flutter web application for fleet management, real-time vehicle tracking, and driver monitoring. Built with Clean Architecture and BLoC pattern for maintainable, scalable code.

## Features

- **Dashboard Overview** - Real-time statistics, APS alerts, and top performers with date filters
- **Live Map** - Real-time vehicle locations with OpenStreetMap integration and WebSocket updates
- **Vehicle Management** - CRUD operations with device/driver assignment validation
- **Driver Management** - Driver profiles, performance tracking, and APS scores
- **Trip Logs** - Historical trip data and route visualization with date filtering
- **Event Monitoring** - Driver behavior alerts (fatigue, overspeeding, rash driving)
- **APS Statistics** - Comprehensive safety analytics and trends
- **Multi-tenant Support** - Admin and Fleet Owner dashboards with role-based access

## Tech Stack

- **Framework**: Flutter 3.9+
- **State Management**: flutter_bloc (Cubit pattern)
- **Architecture**: Clean Architecture with Feature-first organization
- **DI**: get_it
- **HTTP Client**: Dio with interceptors
- **Maps**: flutter_map with OpenStreetMap
- **Real-time**: WebSocket for live vehicle updates
- **Error Handling**: Dartz (Either pattern)
- **UI Components**: Custom widgets with Google Fonts

## Project Structure

```
lib/
├── core/                    # Shared/common code
│   ├── config/              # App configuration
│   ├── constants/           # API constants
│   ├── di/                  # Dependency injection
│   ├── error/               # Error handling (Failures)
│   ├── network/             # API client, interceptors
│   ├── services/            # Shared services (WebSocket, Upload)
│   ├── theme/               # App theming (colors, styles)
│   └── widgets/             # Reusable widgets
├── features/                # Feature modules
│   ├── auth/                # Authentication
│   │   ├── data/            # Data sources, models, repositories
│   │   ├── domain/          # Entities, repository interfaces
│   │   └── presentation/    # Pages, widgets, BLoC
│   ├── dashboard/           # Main dashboard & fleet dashboard
│   ├── drivers/             # Driver management
│   ├── vehicles/            # Vehicle management
│   ├── events/              # Event monitoring
│   └── aps_stats/           # APS statistics
└── main.dart                # Entry point
```

Each feature follows Clean Architecture with three layers:
- **Data**: Remote data sources, models, repository implementations
- **Domain**: Entities, repository interfaces, use cases
- **Presentation**: Pages, widgets, BLoC/Cubit state management

## Prerequisites

- Flutter SDK 3.9.2 or higher
- Dart SDK 3.0+
- Web browser (Chrome recommended for development)

## Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd sapience_dashboard
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run in development mode**
   ```bash
   flutter run -d chrome --web-port=8080
   ```

## Configuration

### Environment Variables

The app supports configuration via Dart defines:

| Variable | Description | Default |
|----------|-------------|---------|
| `API_URL` | Backend API base URL | `https://api.copilotai.click/api` |
| `ENV` | Environment (development/production) | `production` |
| `ENABLE_LOGGING` | Enable debug logging | `false` |

### Usage Examples

**Development with local backend:**
```bash
flutter run -d chrome \
  --dart-define=API_URL=http://localhost:8081/api \
  --dart-define=ENV=development \
  --dart-define=ENABLE_LOGGING=true
```

**Production build:**
```bash
flutter build web --release \
  --dart-define=API_URL=https://api.copilotai.click/api \
  --dart-define=ENV=production
```

## Production Deployment

### Build for Production

```bash
# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Build release version
flutter build web --release \
  --dart-define=API_URL=https://api.copilotai.click/api \
  --dart-define=ENV=production
```

### Deploy to Nginx

```bash
# Remove old files
sudo rm -rf /var/www/html/*

# Copy new build
sudo cp -r build/web/* /var/www/html/

# Set permissions
sudo chown -R www-data:www-data /var/www/html/
sudo chmod -R 755 /var/www/html/
```

### Nginx Configuration

Create `/etc/nginx/sites-available/sapience-dashboard`:

```nginx
server {
    listen 80;
    server_name your-domain.com;
    root /var/www/html;
    index index.html;

    # Enable gzip compression
    gzip on;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml;

    # Handle Flutter web routing
    location / {
        try_files $uri $uri/ /index.html;
    }

    # Cache static assets
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
}
```

Enable the site:
```bash
sudo ln -s /etc/nginx/sites-available/sapience-dashboard /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### SSL with Let's Encrypt

```bash
sudo apt install certbot python3-certbot-nginx
sudo certbot --nginx -d your-domain.com
```

## API Endpoints

The dashboard connects to the following backend endpoints:

### Authentication
| Endpoint | Description |
|----------|-------------|
| `POST /auth/login` | User authentication |
| `POST /auth/logout` | User logout |
| `POST /auth/forgot-password` | Password reset request |

### Dashboard
| Endpoint | Description |
|----------|-------------|
| `GET /admin-dashboard` | Admin dashboard statistics |
| `GET /fleet-dashboard` | Fleet owner dashboard |
| `GET /aps-stats` | APS statistics and trends |

### Vehicles
| Endpoint | Description |
|----------|-------------|
| `GET /get-vehicles` | List vehicles with APS scores |
| `GET /get-vehicle/:id` | Vehicle details |
| `POST /create-vehicle` | Create new vehicle |
| `POST /edit-vehicle/:id` | Update vehicle |
| `DELETE /delete-vehicle/:id` | Delete vehicle |
| `GET /vehicle-live-location/:id` | Real-time location |
| `GET /trip-logs/:id` | Trip history |
| `GET /routes-by-date/:id` | Routes by date |

### Drivers
| Endpoint | Description |
|----------|-------------|
| `GET /get-drivers` | List drivers with APS scores |
| `GET /get-all-drivers` | All drivers (for dropdowns) |
| `POST /create-driver` | Create new driver |
| `POST /edit-driver/:id` | Update driver |
| `DELETE /delete-driver/:id` | Delete driver |

### Events
| Endpoint | Description |
|----------|-------------|
| `GET /get-events` | List events with filters |
| `GET /recent-alerts` | Recent alerts for feed |

### WebSocket
| Endpoint | Description |
|----------|-------------|
| `WS /ws` | Real-time vehicle location updates |

## Key Features

### APS (Accident Prevention System) Scoring

The dashboard displays APS scores for vehicles and drivers based on safety events:

| Event Type | Description |
|------------|-------------|
| Sleeping | Driver detected as sleeping/drowsy |
| Yawning | Driver detected as fatigued |
| OverSpeeding | Vehicle exceeding speed limit |
| RashDriving | Sudden acceleration/braking |
| NoFace | Driver face not detected |

Lower event counts = Higher APS score = Safer driving

### Real-time Updates

- **WebSocket Connection**: Live vehicle location updates
- **Auto-refresh**: Dashboard data refreshes periodically
- **Live Status**: Vehicle running/idle status in real-time

### Assignment Validation

The system enforces one-to-one relationships:
- One device can only be assigned to one vehicle
- One driver can only be assigned to one vehicle
- UI shows "(In use)" for already-assigned items

## Development

### Running Tests

```bash
flutter test
```

### Code Analysis

```bash
flutter analyze
```

### Format Code

```bash
dart format lib/
```

### Build Commands

```bash
# Development build
flutter build web

# Production build with optimizations
flutter build web --release --no-tree-shake-icons

# Build with custom API URL
flutter build web --release \
  --dart-define=API_URL=https://your-api.com/api
```

## Troubleshooting

### CORS Issues

If you encounter CORS errors, ensure your backend allows requests from your frontend domain:

```go
// In Go backend main.go
router.Use(cors.New(cors.Config{
    AllowOrigins:     []string{"https://your-frontend-domain.com"},
    AllowMethods:     []string{"GET", "POST", "PUT", "DELETE", "OPTIONS"},
    AllowHeaders:     []string{"Origin", "Content-Type", "Authorization"},
    AllowCredentials: true,
}))
```

### Build Errors

If you encounter build errors after updating:
```bash
flutter clean
flutter pub get
flutter build web --release
```

### Map Not Loading

Ensure you have internet connectivity. The app uses OpenStreetMap tiles which require network access.

## License

Proprietary - All rights reserved.

## Support

For support, contact the development team.

