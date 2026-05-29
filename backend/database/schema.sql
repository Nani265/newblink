-- Sapience SQLite schema (reference; applied automatically by database/migrate)

CREATE TABLE users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL DEFAULT '',
    last_name TEXT NOT NULL DEFAULT '',
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    phone TEXT NOT NULL DEFAULT '',
    phone_code TEXT NOT NULL DEFAULT '+1',
    profile_pic TEXT NOT NULL DEFAULT '',
    fleet_image TEXT NOT NULL DEFAULT '',
    role TEXT NOT NULL DEFAULT 'fleet_owner',
    status INTEGER NOT NULL DEFAULT 1,
    is_api INTEGER NOT NULL DEFAULT 0,
    api_url TEXT NOT NULL DEFAULT '',
    interval_sec INTEGER NOT NULL DEFAULT 0,
    email_verified_at TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE vehicles (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_code TEXT NOT NULL DEFAULT '',
    vehicle_name TEXT NOT NULL,
    plate_number TEXT NOT NULL,
    vehicle_image TEXT NOT NULL DEFAULT '',
    device_id INTEGER,
    assign_device_id INTEGER,
    owner_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    fleet_id INTEGER,
    sleeping_count INTEGER NOT NULL DEFAULT 0,
    ec_sleeping_count INTEGER NOT NULL DEFAULT 0,
    yawning_count INTEGER NOT NULL DEFAULT 0,
    over_speeding_count INTEGER NOT NULL DEFAULT 0,
    no_face_count INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1,
    total_kilometers REAL NOT NULL DEFAULT 0,
    aps_score REAL NOT NULL DEFAULT 5,
    last_call TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE drivers (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    owner_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    fleet_id INTEGER,
    name TEXT NOT NULL,
    phone TEXT NOT NULL DEFAULT '',
    licence_number TEXT,
    licence_image TEXT,
    image TEXT,
    status INTEGER NOT NULL DEFAULT 1,
    aps_score REAL NOT NULL DEFAULT 5,
    vehicle_id INTEGER REFERENCES vehicles(id) ON DELETE SET NULL,
    face_id TEXT,
    face_registered_at TEXT,
    face_s3_key TEXT,
    face_s3_url TEXT,
    rekognition_external_id TEXT,
    face_registration_status TEXT NOT NULL DEFAULT 'pending',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE trip_logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id INTEGER REFERENCES drivers(id) ON DELETE SET NULL,
    start_time TEXT NOT NULL,
    end_time TEXT,
    distance_km REAL NOT NULL DEFAULT 0,
    avg_speed REAL NOT NULL DEFAULT 0,
    max_speed REAL NOT NULL DEFAULT 0,
    start_lat REAL,
    start_lng REAL,
    end_lat REAL,
    end_lng REAL,
    route_json TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE live_vehicle_data (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    owner_id INTEGER NOT NULL DEFAULT 0,
    device_id TEXT NOT NULL DEFAULT '',
    latitude REAL NOT NULL,
    longitude REAL NOT NULL,
    speed REAL NOT NULL DEFAULT 0,
    acceleration REAL NOT NULL DEFAULT 0,
    driver_status TEXT NOT NULL DEFAULT 'Active',
    driver_id TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE live_locations (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id TEXT NOT NULL UNIQUE,
    stream_id TEXT NOT NULL DEFAULT '',
    device_id TEXT NOT NULL DEFAULT '',
    latitude REAL NOT NULL,
    longitude REAL NOT NULL,
    speed REAL NOT NULL DEFAULT 0,
    accuracy REAL NOT NULL DEFAULT 0,
    timestamp TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'online',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE aps_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id INTEGER REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id INTEGER REFERENCES drivers(id) ON DELETE SET NULL,
    owner_id INTEGER NOT NULL DEFAULT 0,
    event_type TEXT NOT NULL,
    image_url TEXT,
    thumbnail_url TEXT,
    latitude REAL,
    longitude REAL,
    created_at TEXT NOT NULL
);

CREATE TABLE devices (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    device_id TEXT NOT NULL UNIQUE,
    device_type TEXT NOT NULL DEFAULT 'DC',
    serial_number TEXT NOT NULL DEFAULT '',
    access_token TEXT NOT NULL DEFAULT '',
    timestamp TEXT NOT NULL DEFAULT '',
    state TEXT NOT NULL DEFAULT 'manufactured',
    status TEXT NOT NULL DEFAULT 'available',
    owner_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    fleet_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    vehicle_id INTEGER REFERENCES vehicles(id) ON DELETE SET NULL,
    first_data_at TEXT,
    last_data_received_at TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE password_reset_tokens (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    email TEXT NOT NULL,
    token TEXT NOT NULL UNIQUE,
    expires_at TEXT NOT NULL,
    used_at TEXT,
    created_at TEXT NOT NULL
);

CREATE TABLE user_settings (
    user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    payload_json TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE app_records (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    kind TEXT NOT NULL,
    owner_id INTEGER,
    status TEXT NOT NULL DEFAULT '',
    payload_json TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE notifications (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    is_read INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);

CREATE TABLE form_submissions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER,
    form_type TEXT NOT NULL,
    payload_json TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE TABLE vehicle_driver_assignments (
    vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id INTEGER NOT NULL REFERENCES drivers(id) ON DELETE CASCADE,
    assigned_at TEXT NOT NULL,
    PRIMARY KEY (vehicle_id, driver_id)
);
