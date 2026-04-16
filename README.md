# Smart Lockbox System

**Course:** SYSC3010-A: Computer Systems Development Project  
**Group:** L2-G1    
**GitHub:** https://github.com/SYSC3010W26/team-project-repo-l2-g1

| Name | Node | Role |
|------|------|------|
| Manoj Kuppuswamy Thyagarajan | Node 1 | Authentication Backend + Mobile App GUI|
| Wenxuan Han | Node 2 | Website GUI |
| Senura Dissanayake | Node 3 | Computer Vision for QR Scanning |
| Arsh Jameel | Node 4 | Actuator |

---

## Project Images

| | |
|---|---|
| ![Authorized access](./assets/success.jpg) | ![Unauthorized access](./assets/fail.jpg) |
| *Sense HAT green flash — authorized access* | *Sense HAT red flash — unauthorized access* |

---

## Project Summary

The Smart Lockbox System is a distributed access control platform built on four Raspberry Pi 4 nodes, designed for real estate property showings. Traditional lockboxes provide no identity verification, and no access audit trail. This system addresses those gaps by supporting three independent authentication methods: QR code scanning, RFID tag reading, and 4-digit PIN entry via an IR remote, all enforced within configurable time-limited access windows.

An agent books a time slot through the dashboard on the Website GUI or the Flutter mobile app GUI. Node 1 generates a time-limited QR code and emails it to the visitor. At the property, the visitor authenticates using their QR code scanned by Node 3's camera. As a fallback mechanism, they can also scan their preregistered RFID card, or the randomly generated PIN number they received from the GUI interface via the keypad. Node 1 validates all credentials against a local SQLite database and dispatches lock commands to Node 4, which physically actuates the solenoid lock via a 5V relay. The Sense HAT LED matrix flashes green on success or red on failure, and a buzzer sounds the alarm on unauthorized access. All access events are logged to Firebase and both the GUI interfaces in real time.

---

## Repository Structure

```
team-project-repo-l2-g1/
│
├── LockBox/                        # Main project code (all four nodes)
│   ├── node1/                      # Authentication backend + Flutter app (Manoj)
│   ├── node2/                      # Flask web frontend (Wenxuan)
│   ├── node3/                      # QR code scanner (Senura)
│   └── node4/                      # Actuator node (Arsh)
│
├── end-to-end-demo/                # Snapshot of code used during the end-to-end demo
│   ├── node1-demo/
│   ├── node2-demo/
│   ├── node3-demo/
│   └── node4-demo/
│
├── unit-test-demo/                 # Snapshot of code used during the unit test demo
│   ├── node1-test/
│   ├── node2-test/
│   ├── node3-test/
│   └── node4-test/
│
└── weekly-updates/                 # Weekly progress reports submitted throughout the term
    ├── Week3/ ... Week13/
```

### LockBox Directory (detailed)

```
LockBox/
│
├── node1/
│   ├── lockbox_app/                # Flutter mobile app
│   │   └── lib/
│   │       ├── main.dart           # App entry point and Firebase init
│   │       ├── theme.dart          # App-wide colors and styling
│   │       ├── notification_service.dart  # Push notification scheduling
│   │       └── screens/            # Login, register, home, booking, QR, access log
│   └── Pi/
│       ├── node1_listener.py       # Main MQTT listener and auth logic
│       └── db_setup.py             # SQLite schema initialization
│
├── node2/
│   ├── app.py                      # Flask web server and routes
│   ├── firebase_client.py          # Firebase REST API client
│   ├── mqtt_client.py              # MQTT booking publisher
│   └── templates/                  # HTML templates (login, register, booking, dashboard)
│
├── node3/
│   ├── QR_Detection_Code.py        # Main QR scanning script
│   ├── lockbox_enclosure.stl       # 3D model for the main enclosure
│   ├── lockbox_covers.stl          # 3D model for the enclosure covers
│   ├── face_rec_test.py            # Experimental face recognition (not in final design)
│   └── iterative_QR_and_YOLO.py    # Experimental YOLO detection (not in final design)
│
└── node4/
    ├── actuator_logic.py           # Main entry point
    ├── requirements.txt            # Python dependencies
    ├── system-setup/
    │   ├── gpio_setup.py           # GPIO, Sense HAT, buzzer initialization
    │   ├── solenoid_setup.py       # Unlock, lock, buzz, relock logic
    │   ├── keypad_setup.py         # IR remote NEC decoding and PIN handling
    │   ├── rfid_setup.py           # RFID polling and tag persistence
    │   └── mqtt_setup.py           # MQTT config, topics, and callbacks
    └── debug-tools/
        ├── authorized_tags.json    # Persisted authorized RFID tag IDs
        ├── authorized_pins.json    # Persisted authorized PINs
        ├── printRemoteHex.py       # IR hex code mapping utility
        └── rfid_test.py            # Standalone RFID scan test
```

---
 
## Hardware Requirements
 
Each node requires a **Raspberry Pi 4** on the same WiFi network.
 
| Node | Additional Hardware |
|------|---------------------|
| Node 1 | None beyond the Pi |
| Node 2 | None beyond the Pi |
| Node 3 | Pi Camera Module v2 (CSI-2), Sense HAT |
| Node 4 | MFRC522 RFID reader, Elegoo 21-button IR remote + 1838 IR receiver, passive buzzer, solenoid lock, 5V relay module, 6V power supply, Raspberry Pi Sense HAT |
 
---
 
## Installation

```bash
# Clone the Repository
git clone git@github.com:SYSC3010W26/team-project-repo-l2-g1.git   

# Required Python libraries
pip install -r requirements.txt --break-system-packages
```

### Node 1 — Authentication Backend
 
```bash
cd LockBox/node1/Pi
 
# Initialize SQLite database (first time only)
python3 db_setup.py
 
# Place Firebase credentials file
cp /path/to/firebase_key.json .
 
# Enable and start Mosquitto broker
sudo systemctl enable mosquitto
sudo systemctl start mosquitto
```

> [!NOTE]
> Update `SENDER_EMAIL`, `SENDER_PASSWORD`, and `OWNER_EMAIL` in `qr_generator.py` and `anomaly_alert.py` with your Gmail credentials.
 
### Node 1 — Flutter App
 
```bash
cd LockBox/node1/lockbox_app
flutter pub get
flutter run
```

> [!NOTE]
> Requires Flutter SDK 3.x or later. Run `flutter doctor` to verify your setup.
 
### Node 2 — Web Frontend
 
```bash
cd LockBox/node2
```

> [!NOTE]
> Update `MQTT_BROKER` in `mqtt_client.py` to Node 1's IP address.
 
### Node 3 — QR Scanner
 
```bash
cd LockBox/node3
sudo apt install sense-hat python3-picamera2
```

> [!NOTE]
> Update the MQTT broker IP and Firebase URL in `QR_Detection_Code.py`.
 
### Node 4 — Actuator
 
```bash
cd LockBox/node4
sudo apt-get install mosquitto-clients -y
```

> [!NOTE]
> Update `BROKER_IP` in `system-setup/mqtt_setup.py` to Node 1's IP address.

---

## Running the System

Start the nodes in this order:

**1. Node 1 — Backend**
```bash
cd LockBox/node1/Pi
python3 node1_listener.py
```

**2. Node 2 — Web Frontend**
```bash
cd LockBox/node2
python3 app.py
# Open http://<Node2-IP>:5000 in a browser
```

**3. Node 3 — QR Scanner**
```bash
cd LockBox/node3
python3 QR_Detection_Code.py
```

**4. Node 4 — Actuator**
```bash
cd LockBox/node4
sudo pigpiod
python3 actuator_logic.py
```

> [!NOTE]
> **Node 1 Flutter App** — build and run on your Android device via Android Studio or `flutter run`.

