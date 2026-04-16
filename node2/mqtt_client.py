# mqtt_client.py
# Node 2 - MQTT Communication Module

import json
import uuid
import time
from datetime import datetime, timezone
import paho.mqtt.client as mqtt

# MQTT Topics
MQTT_TOPIC_BOOKING = "lockbox/booking/new"  # Node 2 → Node 1: Create booking slot
MQTT_BROKER = "172.17.146.50"              
MQTT_PORT = 1883

# Connection state flag
_is_connected = False

# Client setup
mqtt_client = mqtt.Client(client_id="node2_frontend")


def get_timestamp():
    return datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')


def format_datetime(dt):
    if isinstance(dt, datetime):
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.strftime('%Y-%m-%dT%H:%M:%SZ')
    return dt

#Generate a unique booking code for the slot
def generate_booking_code():
    return f"BK{uuid.uuid4().hex[:8].upper()}"


# Callbacks
def on_connect(client, userdata, flags, rc):
    global _is_connected
    if rc == 0:
        _is_connected = True
        print("[MQTT] Connected to Node 1 successfully")
    else:
        _is_connected = False
        print(f"[MQTT] Connection failed with code {rc}")


def on_disconnect(client, userdata, rc):
    global _is_connected
    _is_connected = False
    print("[MQTT] Disconnected from Node 1")


def on_publish(client, userdata, mid):
    print(f"[MQTT] Message {mid} published successfully")


# Set callbacks
mqtt_client.on_connect = on_connect
mqtt_client.on_disconnect = on_disconnect
mqtt_client.on_publish = on_publish


def connect_mqtt():
    try:
        mqtt_client.connect(MQTT_BROKER, MQTT_PORT, keepalive=60)
        mqtt_client.loop_start()
        # Wait up to 3 seconds for connection to establish
        for i in range(30):
            if _is_connected:
                break
            time.sleep(0.1)
        return _is_connected
    except Exception as e:
        print(f"[MQTT] Broker unavailable, running without MQTT: {e}")
        return False


def disconnect_mqtt():
    try:
        mqtt_client.loop_stop()
        mqtt_client.disconnect()
        print("[MQTT] Disconnected")
    except Exception as e:
        print(f"[MQTT] Disconnect error (safe to ignore): {e}")


def publish_booking(user_id, email, name, slot_start, slot_end, method, booking_date):
    """
    Publish a booking to Node 1 via MQTT.
    Node 1 receives and stores the booking in SQLite.
    """
    if not _is_connected:
        print("[MQTT] Not connected to broker — attempting reconnect...")
        connect_mqtt()

    if not _is_connected:
        print("[MQTT] Still not connected — cannot publish booking")
        return False

    booking_code = generate_booking_code()
    formatted_slot_start = format_datetime(slot_start)
    formatted_slot_end = format_datetime(slot_end)

    payload = {
        "booking_code": booking_code,
        "userid": user_id,
        "email": email,
        "name": name,
        "method": method,
        "date": booking_date , 
        "slot_start": formatted_slot_start,
        "slot_end": formatted_slot_end,
        "timestamp": get_timestamp()
    }

    json_payload = json.dumps(payload)

    print(f"[MQTT] Publishing booking to Node 1:")
    print(f"  - Topic: {MQTT_TOPIC_BOOKING}")
    print(f"  - Booking code: {booking_code}")
    print(f"  - Name: {name}")
    print(f"  - Method: {method}")
    print(f"  - Payload: {json_payload}\n")

    try:
        result = mqtt_client.publish(MQTT_TOPIC_BOOKING, json_payload, qos=1)
        if result.rc == mqtt.MQTT_ERR_SUCCESS:
            print("[MQTT] Successfully published")
            return True
        else:
            print(f"[MQTT] Failed to publish, rc={result.rc}")
            return False
    except Exception as e:
        print(f"[MQTT] Publish error: {e}")
        return False



connect_mqtt()








