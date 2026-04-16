# Lockbox Access Control System Node 1

**Course:** SYSC 3010  
**Project Title:** Lockbox Access Control System  
**Node 1:** Flutter Mobile App
**Name:** Manoj Kuppuswamy Thyagarajan
**Student Number:** 101166589


## Project Summary

Node 1 is the central backend hub and mobile interface of the Lockbox Access Control System. The Raspberry Pi backend connects to a local Mosquitto MQTT broker and listens for authentication requests validating PIN, RFID, and QR code attempts against a local SQLite database, then publishing UNLOCK or BUZZ commands to the physical lock controller. When a booking is made through the Flutter app, the Pi detects it via Firebase, generates a time-limited single-use QR code, and emails it directly to the user. It syncs user data and access logs bidirectionally between SQLite and Firebase Realtime Database, watches for QR scan events from the scanner node, and runs a daily cleanup of expired codes. Any failed access attempt triggers an email alert to the property owner. The Flutter mobile app allows registered users to log in, book property viewing time slots, view their QR codes, and monitor a live access log. It sends push notification reminders 30 minutes before each booked slot and alerts the user in real time when a failed access attempt is detected at the lockbox.

---

## Repository Structure

```
LockBox/Node 1/
├── lockbox_app/                   # Flutter mobile app
│   ├── lib/
│   │   ├── main.dart              # App entry point, Firebase init, theme setup
│   │   ├── theme.dart             # App-wide colors and email sanitizer utility
│   │   ├── ui_helpers.dart        # Reusable widgets and animations
│   │   ├── notification_service.dart  # Local push notification scheduling
│   │   └── screens/
│   │       ├── login_screen.dart           # Firebase Auth login screen
│   │       ├── register_screen.dart        # New user registration screen
│   │       ├── home_screen.dart            # Main dashboard with bottom nav
│   │       ├── booking_create_screen.dart  # Time slot picker and booking flow
│   │       ├── bookings_screen.dart        # Bookings list with QR access
│   │       ├── qr_screen.dart              # Full-screen QR code display
│   │       └── access_log_screen.dart      # Live access log from Firebase
│   ├── android/
│   ├── ios/
│   ├── firebase.json
│   ├── pubspec.yaml
│   └── README.md
│
└── Pi/                            # Raspberry Pi backend
    ├── node1_listener.py          # Main hub: MQTT auth logic, Firebase sync, scheduler
    ├── firebase_sync.py           # All Firebase read/write/watch operations
    ├── qr_generator.py            # QR code generation and email delivery
    ├── anomaly_alert.py           # Email alert on failed access attempts
    ├── db_setup.py                # SQLite database schema initialization
    ├── firebase_key.json          # Firebase service account key (not committed)
    ├── lockbox.db                 # SQLite database (auto-created on first run)
    ├── QR_Code_Generation/        # Generated QR code PNG files
    └── README.md
```

**`Pi/node1_listener.py`**
The central hub of the system. Connects to the local Mosquitto MQTT broker and listens for authentication requests from other nodes (PIN, RFID, and QR). Validates each attempt against the SQLite database, then publishes either an UNLOCK or BUZZ command back to the lock controller. Also runs a daily scheduler to clean up expired QR codes.

**`Pi/firebase_sync.py`**
Handles all communication with Firebase Realtime Database. Syncs users and access logs between Firebase and SQLite, pushes QR code records and lock status updates to Firebase, and runs background listeners that watch for new bookings from the Flutter app, new user registrations, and QR scan events from the scanner node.

**`Pi/qr_generator.py`**
Generates a time-limited, single-use QR code for a booked time slot. Creates a SHA-256 hash as the code, saves it to SQLite and Firebase, exports it as a PNG image, and emails it to the user as an attachment. Supports multiple email providers and uses the booking's start and end times to enforce the validity window.

**`Pi/anomaly_alert.py`**
Sends an email alert to the property owner whenever a failed access attempt is detected. The alert includes the user ID (if known), the authentication method used, the timestamp of the attempt, and a photo attachment if one was captured by the scanner node at the time of the failed attempt.

**`Pi/db_setup.py`**
Initializes the local SQLite database by creating the three required tables: `users` (stores name, email, RFID code, and hashed PIN), `qrcodes` (stores generated codes with validity windows and used status), and `accesslog` (records every access attempt with method, result, and optional photo path).

**`lockbox_app/lib/main.dart`**
Entry point of the Flutter app. Initializes Firebase with the project credentials, sets the system UI overlay style, and launches the app at the login screen using a dark theme built from the custom `AppColors` palette.

**`lockbox_app/lib/screens/home_screen.dart`**
The main screen after login. Contains a bottom navigation bar with Home, Bookings, and Access Log tabs. Watches Firebase for new failed access attempts in real time and shows a snackbar alert. The Home tab shows the user's next booking, lockbox live status, a viewing checklist, and a how-it-works guide.

**`lockbox_app/lib/screens/booking_create_screen.dart`**
Allows users to pick a date and 30-minute time slots for a property viewing. Checks Firebase for already-taken slots, lets the user choose a failsafe method (RFID or PIN), and writes a `pending_bookings` entry to Firebase to trigger QR generation on the Pi. Schedules a local push notification 30 minutes before the slot.

**`lockbox_app/lib/screens/bookings_screen.dart`**
Displays all of the user's bookings from Firebase with Active, Used, and Expired status. Active bookings can be tapped to view the QR code. Supports swipe-to-delete to cancel an active booking, which removes it from Firebase and cancels its notification.

---

## Installation Instructions

### Pi Backend

> Runs on **Raspberry Pi OS** (Bullseye or Bookworm).

#### 1. Update the system

```bash
sudo apt update && sudo apt upgrade -y
```

#### 2. Install system dependencies

```bash
sudo apt install -y python3-pip python3-dev sqlite3 mosquitto mosquitto-clients
sudo apt install -y libjpeg-dev zlib1g-dev libpng-dev
```

#### 3. Install Python packages

```bash
pip3 install paho-mqtt firebase-admin bcrypt qrcode[pil] schedule
```

> On Raspberry Pi OS Bookworm, add `--break-system-packages` if pip3 refuses:
> ```bash
> pip3 install --break-system-packages paho-mqtt firebase-admin bcrypt qrcode[pil] schedule
> ```

#### 4. Add Firebase credentials

Place your Firebase service account key in the `Pi/` directory:

```
Pi/firebase_key.json
```

Download from Firebase Console → Project Settings → Service Accounts → Generate new private key.

#### 5. Configure email credentials

In both `qr_generator.py` and `anomaly_alert.py`, update:

```python
SENDER_EMAIL    = "your_email@gmail.com"
SENDER_PASSWORD = "your_16_char_app_password"
```

In `anomaly_alert.py`, also update:

```python
OWNER_EMAIL = "owner_email@gmail.com"
```

To generate a Gmail App Password: Google Account → Security → 2-Step Verification → App Passwords.

#### 6. Add a `.gitignore` in `Pi/`

```
firebase_key.json
lockbox.db
QR_Code_Generation/
__pycache__/
```

#### 7. Initialize the database

```bash
cd Pi/
python3 db_setup.py
mkdir -p QR_Code_Generation
```

---

### Flutter App

> Requires Flutter SDK 3.x or later and Android Studio or VS Code.

#### 1. Install Flutter

https://docs.flutter.dev/get-started/install

Verify:

```bash
flutter doctor
```

#### 2. Install dependencies

```bash
cd lockbox_app/
flutter pub get
```

#### 3. Firebase is pre-configured in `main.dart`

If connecting to a different Firebase project, update the `FirebaseOptions` in `main.dart` with your own credentials.

#### 4. Enable Firebase Authentication

Firebase Console → Authentication → Sign-in method → Enable **Email/Password**.

---

## How to Run

### Start the Pi Backend

```bash
# Start Mosquitto
sudo systemctl enable mosquitto
sudo systemctl start mosquitto

# Start Node 1
cd Pi/
python3 node1_listener.py
```

**Auto-start on boot:**

```bash
sudo nano /etc/systemd/system/lockbox-node1.service
```

```ini
[Unit]
Description=Lockbox Node 1
After=network-online.target mosquitto.service
Wants=network-online.target

[Service]
Type=simple
User=pi
WorkingDirectory=/home/pi/TEAM-PROJECT-REPO-L2-G1/LockBox/Node 1/Pi
ExecStart=/usr/bin/python3 /home/pi/TEAM-PROJECT-REPO-L2-G1/LockBox/Node 1/Pi/node1_listener.py
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable lockbox-node1
sudo systemctl start lockbox-node1
```

### Start the Flutter App

```bash
cd lockbox_app/
flutter run
```

---

## Verifying the Installation

### Pi Backend

When Node 1 starts correctly you should see:

```
Synced X users from Firebase → SQLite.
[Firebase] Watching pending_bookings/ for Flutter app bookings...
[Firebase] Watching users/ for new Node 2 registrations...
[Firebase] Watching qr_scans/ for Node 3 QR scan events...
[Cleanup] Scheduler started cleanup runs every 24 hours
Node 1 listening on PIN, RFID, QR, booking, admin PIN, and lock state topics...
```

To verify MQTT is working:

```bash
mosquitto_pub -t "lockbox/auth/rfid" -m '{"rfidcode": "TESTCARD"}'
```

Node 1 should log the message and respond with an access denied result.

To verify Firebase sync, check your Firebase Realtime Database console `users/` and `accesslog/` should populate after first run.

### Flutter App

When the app launches correctly you should see:

- The Lockbox login screen with the lock icon and gradient button
- You can register a new account and be taken to the home dashboard
- The Home tab loads your name, next booking, and lockbox status from Firebase
- The Bookings tab shows your QR codes filtered by Active / Past
- The Access Log tab shows live entries from Firebase with granted/denied status

To verify end-to-end: create a booking in the app the Pi should detect the `pending_bookings` entry, generate a QR code, and send it to the registered email.