# Node 4 — Actuator

---

**Course:** SYSC3010-A: Computer Systems Development Project  
**Group:** L2-G1  
**Author:** Arsh Jameel, 101288058 

---

## Overview

Node 4 is the physical actuator of the Smart Lockbox System. It receives lock commands from Node 1 via MQTT and operates the solenoid lock, Sense HAT LED matrix, and buzzer in response. It also handles two local authentication inputs: an MFRC522 RFID reader and an Elegoo IR remote for 4-digit PIN entry.

---

## Hardware

| Component | Interface | GPIO |
|-----------|-----------|------|
| Solenoid lock (via 5V relay) | GPIO OUT | GPIO 21 |
| Passive buzzer | GPIO PWM | GPIO 26 |
| IR receiver (1838) | pigpio | GPIO 12 |
| MFRC522 RFID reader | SPI | GPIO 8, 9, 10, 11, 25 |
| Raspberry Pi Sense HAT | I2C | GPIO header |

---

## Directory Structure

```
LockBox/node4/
├── actuator_logic.py           # Main entry point
├── system-setup/
│   ├── gpio_setup.py           # GPIO, SenseHAT, and buzzer initialization
│   ├── solenoid_setup.py       # Unlock, lock, buzz, relock logic
│   ├── keypad_setup.py         # IR remote NEC decoding and PIN handling
│   ├── rfid_setup.py           # RFID polling and tag persistence
│   └── mqtt_setup.py           # MQTT config, topics, and callbacks
└── debug-tools/
    ├── authorized_tags.json    # Persisted authorized RFID tag IDs
    ├── authorized_pins.json    # Persisted authorized PINs
    ├── printRemoteHex.py       # Standalone test to print hex codes from corresponding IR remote buttons
    └── rfid_test.py            # Standalone test to get tag IDs from scanned RFID cards
```

---

## Installation

```bash
# Install MQTT network protocol
sudo apt-get install mosquitto mosquitto-cients -y

# Install dependencies
pip install -r requirements.txt --break-system-packages
```

---

## Configuration

Open `system-setup/mqtt_setup.py` and set `BROKER_IP` to Node 1's IP address:

```python
BROKER_IP = "172.17.158.171"  # Node 1 IP (can be different at the time of demo, check with <hostname -I>)
#BROKER_IP = "localhost"      # uncomment for local testing
```

---

## Requirements

```bash
cd "LockBox/node4/"
sudo pigpiod
python3 actuator_logic.py
```
