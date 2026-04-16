import json
import time
import threading
from mfrc522 import SimpleMFRC522
import gpio_setup as gpio

RFID_TAGS_FILE = "./debug-tools/authorized_tags.json"

rfid_reader      = SimpleMFRC522()
_authorized_tags = set()
_rfid_cooldown   = False

def save_tags():
    try:
        with open(RFID_TAGS_FILE, 'w') as f:
            json.dump(list(_authorized_tags), f)
        print(f"[RFID] Tags saved to {RFID_TAGS_FILE}")
    except Exception as e:
        print(f"[RFID] Failed to save tags: {e}")

def load_tags():
    try:
        with open(RFID_TAGS_FILE, 'r') as f:
            tags = json.load(f)
            _authorized_tags.update(str(t).strip() for t in tags)
        print(f"[RFID] Loaded {len(_authorized_tags)} tag(s) from {RFID_TAGS_FILE}")
    except FileNotFoundError:
        print("[RFID] No saved tags file found, starting fresh")
    except Exception as e:
        print(f"[RFID] Failed to load tags: {e}")

def _clear_rfid_cooldown():
    global _rfid_cooldown
    _rfid_cooldown = False

def rfid_poll_loop(client, topic_rfid_scan, using_localhost, unlock_fn, buzz_fn):
    global _rfid_cooldown
    print("[RFID] Polling started")
    while not gpio._shutdown:
        try:
            tag_id, _ = rfid_reader.read_no_block()
            if tag_id and not _rfid_cooldown:
                tag_id = str(tag_id).strip()
                print(f"[RFID] Tag detected: {tag_id}")
                _rfid_cooldown = True
                threading.Timer(1.5, _clear_rfid_cooldown).start()

                if using_localhost:
                    if tag_id in _authorized_tags:
                        print("[RFID] Authorized (local) - unlocking")
                        unlock_fn(1, None, client)
                    else:
                        print("[RFID] Unauthorized (local)")
                        buzz_fn()
                else:
                    client.publish(topic_rfid_scan, json.dumps({
                        "rfidcode" : tag_id,
                        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
                    }), qos=1)
        except Exception as e:
            print(f"[RFID] Error: {e}")
        time.sleep(0.2)