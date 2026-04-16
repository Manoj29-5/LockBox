# LockBox — Node 3: QR Detection

Node 3 is the QR code scanning node of the **LockBox** security system. Running on a Raspberry Pi, it uses a camera module to continuously scan for QR codes, decodes them, uploads scan events to Firebase Realtime Database, and publishes authentication payloads to the other nodes via MQTT.

---

## Project Structure

    LockBox/
    ├── node1/
    ├── node2/
    ├── node3/
    │   ├── QR_Detection_Code.py       # Main script — active QR scanning node
    │   ├── face_rec_test.py           # Experimental: face recognition (not in final design)
    │   ├── iterative_QR_and_YOLO.py   # Experimental: combined QR + YOLO detection (not in final design)
    │   ├── lockbox_covers.stl         # 3D model — printed enclosure covers
    │   └── lockbox_enclosure.stl      # 3D model — printed main enclosure
    └── node4/

---

## Files

### `QR_Detection_Code.py`
This is the main script used in the final Node 3 implementation. It captures camera frames, detects QR codes using OpenCV, uploads scan results to Firebase, and publishes authentication messages over MQTT.

### `face_rec_test.py`
This file was part of an experimental face recognition feature. It was explored during development but was not stable or reliable enough to be included in the final design.

### `iterative_QR_and_YOLO.py`
This file was another experimental prototype that attempted to combine QR scanning with YOLO-based detection. Like the face recognition script, it was not used in the final version of the project.

### `lockbox_covers.stl`
A 3D model file for the printed covers of the LockBox enclosure.

### `lockbox_enclosure.stl`
A 3D model file for the main printed enclosure used to house the hardware.

---

## How It Works

1. The Raspberry Pi camera captures a live video stream at 640×480.
2. OpenCV's `QRCodeDetector` scans each frame for QR codes.
3. When a code is detected:
   - A green bounding box is drawn around it in the preview window.
   - The decoded value is uploaded to Firebase Realtime Database.
   - The same value is published to the MQTT topic `lockbox/auth/qr`.
4. A startup message is displayed on the Sense HAT LED matrix.
5. The scanner continues running until stopped manually.

---

## Requirements

### Hardware

- Raspberry Pi
- Raspberry Pi Camera Module
- Sense HAT

### Python Packages

Install the required packages with:

```bash
pip install opencv-python-headless picamera2 sense-hat requests paho-mqtt
```

| Package | Purpose |
|---|---|
| `opencv-python-headless` | QR code detection and frame processing |
| `picamera2` | Raspberry Pi camera interface |
| `sense-hat` | LED matrix output on the Sense HAT |
| `requests` | Uploading scan data to Firebase |
| `paho-mqtt` | Publishing authentication messages with MQTT |

> On Raspberry Pi OS, some packages may also require system installation:
>
> ```bash
> sudo apt install sense-hat python3-picamera2
> ```

---

## Configuration

Before running the script, update these values in `QR_Detection_Code.py`:

- MQTT broker IP address and port in `client.connect(...)`
- Firebase Realtime Database URL in `db_url`

For security, sensitive values should not be committed directly to GitHub. Using a `.env` file is recommended.

---

## Running

```bash
python3 QR_Detection_Code.py
```

- The Sense HAT will display a startup message.
- A live preview window named **QR Scanner** will open.
- Press `q` in the preview window or `Ctrl+C` in the terminal to stop the script.

---

## MQTT Payload

When a QR code is successfully scanned, Node 3 publishes a JSON payload like this:

```json
{
  "codehash": "<decoded QR value>",
  "timestamp": "<ISO 8601 UTC timestamp>",
  "node": "node3"
}
```

---

## Firebase Schema

Each QR scan is stored in Firebase under `/qr_scans` as a new object:

```json
{
  "code_hash": "<decoded QR value>",
  "timestamp": "<ISO 8601 UTC timestamp>",
  "source": "Raspberry Pi Node 3"
}
```

---

## Notes

The final implementation of Node 3 uses **QR-based authentication**. The additional Python files in this folder were part of development experimentation and are included for reference, but they were not integrated into the final working system.
