import json
import paho.mqtt.client as mqtt
import rfid_setup as rfid
import keypad_setup as keypad

#BROKER_IP   = "172.17.158.171"  # Node 1 IP
BROKER_IP  = "localhost"       # uncomment for local testing
BROKER_PORT = 1883
TOPIC_SUB       = "lockbox/lock/control"
TOPIC_PUB       = "lockbox/auth/result"
TOPIC_RFID_SCAN = "lockbox/rfid/set"         # Node 4 -> Node 1: scanned tag for auth
TOPIC_RFID_SET  = "lockbox/rfid/set"         # Node 1 -> Node 4: single tag add/remove
TOPIC_RFID_LIST = "lockbox/rfid/authorized"  # Node 1 -> Node 4: full authorized tag list
TOPIC_PIN_SET   = "lockbox/failsafe/pin"     # Node 1 -> Node 4: set authorized PIN
CLIENT_ID       = "node4-actuator"

# Injected by actuator_logic
_unlock_fn = None
_lock_fn   = None
_buzz_fn   = None

def set_callbacks(unlock_fn, lock_fn, buzz_fn):
    global _unlock_fn, _lock_fn, _buzz_fn
    _unlock_fn = unlock_fn
    _lock_fn   = lock_fn
    _buzz_fn   = buzz_fn

def on_connect(client, userdata, flags, reason_code, properties):
    if reason_code == 0:
        print(f"[MQTT] Connected to broker at {BROKER_IP}")
        client.subscribe(TOPIC_SUB, qos=2)
        client.subscribe(TOPIC_RFID_LIST, qos=1)
        client.subscribe(TOPIC_PIN_SET, qos=1)
        print(f"[MQTT] Subscribed to {TOPIC_SUB}, {TOPIC_RFID_LIST}, {TOPIC_PIN_SET}")
    else:
        print(f"[MQTT] Connection failed: {reason_code}")

def on_message(client, userdata, msg):
    try:
        payload = json.loads(msg.payload.decode("utf-8"))
        print(f"[MQTT] Received on {msg.topic}: {payload}")

        if msg.topic == TOPIC_SUB:
            action     = payload.get("action")
            duration_s = payload.get("duration_s", 1)
            user_id    = payload.get("user_id", None)

            if action == "UNLOCK":
                _unlock_fn(duration_s, user_id, client)
            elif action == "LOCK":
                _lock_fn()
            elif action == "BUZZ":
                _buzz_fn()
            else:
                print(f"[WARN] Unknown action: {action}")

        elif msg.topic == TOPIC_RFID_SET:
            tag_id = str(payload.get("rfid_tag_id", "")).strip()
            action = payload.get("action", "add")
            if action == "remove":
                rfid._authorized_tags.discard(tag_id)
                print(f"[RFID] Tag removed: {tag_id}")
            else:
                rfid._authorized_tags.add(tag_id)
                print(f"[RFID] Tag added: {tag_id} | Total: {len(rfid._authorized_tags)}")
            rfid.save_tags()

        elif msg.topic == TOPIC_RFID_LIST:
            tags = payload.get("authorized_tags", payload.get("rfid_tags", []))
            rfid._authorized_tags.clear()
            rfid._authorized_tags.update(str(t).strip() for t in tags)
            print(f"[RFID] Authorized list updated: {len(rfid._authorized_tags)} tag(s)")
            rfid.save_tags()

        elif msg.topic == TOPIC_PIN_SET:
            pin    = str(payload.get("pin", "")).strip()
            action = payload.get("action", "add")
            if not pin:
                print("[PIN] Received empty PIN - ignoring")
            elif action == "remove":
                keypad._authorized_pins.discard(pin)
                print(f"[PIN] PIN removed | Total: {len(keypad._authorized_pins)}")
            else:
                keypad._authorized_pins.add(pin)
                print(f"[PIN] PIN added | Total: {len(keypad._authorized_pins)}")
            keypad.save_pins()

    except json.JSONDecodeError:
        print(f"[ERROR] Could not parse payload: {msg.payload}")
    except Exception as e:
        print(f"[ERROR] Unexpected error: {e}")

def on_disconnect(client, userdata, disconnect_flags, reason_code, properties):
    if reason_code != 0:
        print(f"[MQTT] Unexpected disconnect: {reason_code}. Will auto-reconnect...")