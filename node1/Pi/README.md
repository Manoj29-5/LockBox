# Lockbox Access Control System

**Course:** SYSC 3010  
**Project Title:** Lockbox Access Control System  
**Node 1:** Backend
**Name:** Manoj Kuppuswamy Thyagarajan
**Student Number:** 101166589


## Project Summary

Node 1 is the central backend hub of the Lockbox Access Control System, running on a Raspberry Pi. It connects to a local Mosquitto MQTT broker and listens for authentication requests validating PIN, RFID, and QR code attempts against a local SQLite database, then publishing UNLOCK or BUZZ commands to the physical lock controller. When a booking is made through the Flutter app, Node 1 detects it via Firebase, generates a time  limited single  use QR code, and emails it directly to the user. It syncs user data and access logs bidirectionally between SQLite and Firebase Realtime Database, watches for QR scan events from the scanner node, and runs a daily cleanup of expired codes. Any failed access attempt triggers an email alert to the property owner, with an optional photo attachment captured at the time of the attempt.


## Repository Structure

```
TEAM  PROJECT  REPO  L2  G1/
└── LockBox/
    └── Node 1/
        ├── lockbox_app/          # Flutter mobile app source code
        └── Pi/                   # All Raspberry Pi backend code (Node 1)
            ├── node1_listener.py
            ├── firebase_sync.py
            ├── qr_generator.py
            ├── anomaly_alert.py
            ├── db_setup.py
            ├── firebase_key.json
            ├── lockbox.db
            └── QR_Code_Generation/
```

**`Pi/node1_listener.py`**
The central hub of the system. Connects to the local Mosquitto MQTT broker and listens for authentication requests from other nodes (PIN, RFID, and QR). Validates each attempt against the SQLite database, then publishes either an UNLOCK or BUZZ command back to the lock controller. Also runs a daily scheduler to clean up expired QR codes.

**`Pi/firebase_sync.py`**
Handles all communication with Firebase Realtime Database. Syncs users and access logs between Firebase and SQLite, pushes QR code records and lock status updates to Firebase, and runs background listeners that watch for new bookings from the Flutter app, new user registrations, and QR scan events from the scanner node.

**`Pi/qr_generator.py`**
Generates a time limited, single  use QR code for a booked time slot. Creates a SHA  256 hash as the code, saves it to SQLite and Firebase, exports it as a PNG image, and emails it to the user as an attachment. Supports multiple email providers (Gmail, Outlook, Yahoo, iCloud) and uses the booking's start and end times to enforce the validity window.

**`Pi/anomaly_alert.py`**
Sends an email alert to the property owner whenever a failed access attempt is detected. The alert includes the user ID (if known), the authentication method used, the timestamp of the attempt, and a photo attachment if one was captured by the scanner node at the time of the failed attempt.

**`Pi/db_setup.py`**
Initializes the local SQLite database by creating the three required tables: `users` (stores name, email, RFID code, and hashed PIN), `qrcodes` (stores generated codes with validity windows and used status), and `accesslog` (records every access attempt with method, result, and optional photo path).

**`Pi/firebase_key.json`**
The Firebase service account credentials file downloaded from the Firebase Console. Grants Node 1 admin access to the Firebase Realtime Database and Firebase Auth. This file is not committed to version control and must be added manually.

**`Pi/lockbox.db`**
The local SQLite database file auto  created when `db_setup.py` is run. Stores all users, QR codes, and access log entries. Serves as the primary data source for all authentication decisions made by Node 1.

**`Pi/QR_Code_Generation/`**
Directory where generated QR code PNG images are saved before being emailed. Each file is named using the recipient's sanitized email address and a Unix timestamp to avoid collisions.



## Installation Instructions

> Runs on **Raspberry Pi OS** (Bullseye or Bookworm). Perform these steps on the Node 1 Pi.

### 1. Update the system

```bash
sudo apt update && sudo apt upgrade   y
```

### 2. Install system dependencies

```bash
sudo apt install   y python3  pip python3  dev sqlite3 mosquitto mosquitto  clients
sudo apt install   y libjpeg  dev zlib1g  dev libpng  dev
```

### 3. Install Python packages

```bash
pip3 install paho  mqtt firebase  admin bcrypt qrcode[pil] schedule
```

> On Raspberry Pi OS Bookworm, add `    break  system  packages` if pip3 refuses:
> ```bash
> pip3 install     break  system  packages paho  mqtt firebase  admin bcrypt qrcode[pil] schedule
> ```

### 4. Add your Firebase credentials

Place your Firebase service account key file in the `Pi/` directory:

```
Pi/firebase_key.json
```

Download this from Firebase Console → Project Settings → Service Accounts → Generate new private key.

### 5. Configure email credentials

In both `qr_generator.py` and `anomaly_alert.py`, update these two lines with your Gmail address and App Password:

```python
SENDER_EMAIL    = "your_email@gmail.com"
SENDER_PASSWORD = "your_app_password"
```

To generate a Gmail App Password:
1. Go to your Google Account → Security → 2  Step Verification (enable if not already)
2. Go to Security → App Passwords
3. Generate a password for "Mail" → "Other device", name it "Lockbox"
4. Paste the 16  character password as `SENDER_PASSWORD`

In `anomaly_alert.py`, also update the owner alert email:

```python
OWNER_EMAIL = "owner_email@gmail.com"
```

### 6. Add a `.gitignore`

Create a `.gitignore` in the `Pi/` directory to avoid committing sensitive files:

```
firebase_key.json
lockbox.db
QR_Code_Generation/
__pycache__/
```

### 7. Initialize the database

```bash
cd LockBox/Node\ 1/Pi
python3 db_setup.py
```

### 8. Create the QR output directory

```bash
mkdir   p QR_Code_Generation
```

      

## How to Run

### Start Mosquitto

```bash
sudo systemctl enable mosquitto
sudo systemctl start mosquitto
```

### Start Node 1

```bash
cd LockBox/Node\ 1/Pi
python3 node1_listener.py
```

### Auto  start on boot (recommended)

```bash
sudo nano /etc/systemd/system/lockbox  node1.service
```

Paste:

```ini
[Unit]
Description=Lockbox Node 1
After=network  online.target mosquitto.service
Wants=network  online.target

[Service]
Type=simple
User=pi
WorkingDirectory=/home/pi/TEAM  PROJECT  REPO  L2  G1/LockBox/Node 1/Pi
ExecStart=/usr/bin/python3 /home/pi/TEAM  PROJECT  REPO  L2  G1/LockBox/Node 1/Pi/node1_listener.py
Restart=on  failure
RestartSec=5

[Install]
WantedBy=multi  user.target
```

Then:

```bash
sudo systemctl daemon  reload
sudo systemctl enable lockbox  node1
sudo systemctl start lockbox  node1
```

      

## Verifying the Installation

When Node 1 starts correctly, you should see the following in the terminal:

```
Synced X users from Firebase to SQLite.
[Firebase] Watching pending_bookings/ for Flutter app bookings...
[Firebase] Watching users/ for new Node 2 registrations...
[Firebase] Watching qr_scans/ for Node 3 QR scan events...
[Cleanup] Scheduler started cleanup runs every 24 hours
Node 1 listening on PIN, RFID, QR, booking, admin PIN, and lock state topics...
```

To verify MQTT is working, open a second terminal and publish a test message:

```bash
mosquitto_pub   t "lockbox/auth/rfid"   m '{"rfidcode": "TESTCARD"}'
```

Node 1 should log the received message and respond with an access denied result (since TESTCARD is not in the database).

To verify Firebase sync, check your Firebase Realtime Database console    the `users/` and `accesslog/` nodes should populate after first run.