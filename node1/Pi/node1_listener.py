import sqlite3
import paho.mqtt.client as mqtt
import json
import bcrypt
import threading
import schedule
import time
from datetime import datetime
from qr_generator import generate_qr
from firebase_sync import (
    push_new_log,
    sync_users_from_firebase,
    watch_pending_bookings,
    push_user_to_firebase_auth,
    watch_new_users,
    watch_qr_scans,        
)
from anomaly_alert import send_anomaly_alert


DB = "lockbox.db"

qr_fail_counts = {}
qr_timers      = {}


def get_db():
    return sqlite3.connect(DB)


def validate_pin(userid, pin_input):
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("SELECT pinhash FROM users WHERE id = ?", (userid,))
    row = cursor.fetchone()
    conn.close()
    if row and bcrypt.checkpw(pin_input.encode(), row[0].encode()):
        return True
    return False


def validate_rfid(rfidcode):
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("SELECT id FROM users WHERE rfidcode = ?", (rfidcode,))
    row = cursor.fetchone()
    conn.close()
    return row[0] if row else None


def validate_qr(codehash):
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute('''
        SELECT userid FROM qrcodes
        WHERE codehash = ?
        AND exptime > datetime('now', 'localtime')
        AND used = 0
    ''', (codehash,))
    row = cursor.fetchone()
    if row:
        cursor.execute("UPDATE qrcodes SET used = 1 WHERE codehash = ?", (codehash,))
        conn.commit()
    conn.close()
    return row[0] if row else None


def get_authorized_rfids():
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("SELECT rfidcode FROM users WHERE rfidcode IS NOT NULL")
    rows = cursor.fetchall()
    conn.close()
    return [row[0] for row in rows]


def update_pin_hash(userid, pin):
    conn = get_db()
    cursor = conn.cursor()
    pinhash = bcrypt.hashpw(pin.encode(), bcrypt.gensalt()).decode()
    cursor.execute("UPDATE users SET pinhash = ? WHERE id = ?", (pinhash, userid))
    updated = cursor.rowcount > 0
    conn.commit()
    conn.close()
    return updated


def cleanup_expired_qr_codes():
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute('''
        DELETE FROM qrcodes
        WHERE used = 1
           OR exptime < datetime('now', 'localtime', '-1 day')
    ''')
    deleted = cursor.rowcount
    conn.commit()
    conn.close()
    if deleted > 0:
        print(f"[Cleanup] Removed {deleted} expired/used QR code(s) from SQLite")
    else:
        print("[Cleanup] No expired QR codes to remove")


def start_cleanup_scheduler():
    schedule.every(24).hours.do(cleanup_expired_qr_codes)
    cleanup_expired_qr_codes()

    def scheduler_loop():
        while True:
            schedule.run_pending()
            time.sleep(60)

    t = threading.Thread(target=scheduler_loop, daemon=True)
    t.start()
    print("[Cleanup] Scheduler started — cleanup runs every 24 hours")


def qr_timeout(client, session):
    qr_fail_counts[session] = qr_fail_counts.get(session, 0) + 1
    attempt = qr_fail_counts[session]
    print(f"[Timer] No QR scan received — attempt {attempt}/3 for session {session}")

    if attempt >= 3:
        qr_fail_counts[session] = 0
        qr_timers.pop(session, None)
        print("3 QR attempts failed — activating RFID fallback")
        client.publish("lockbox/lock/control", json.dumps({
            "action": "activate_rfid"
        }))
    else:
        qr_timers.pop(session, None)
        print(f"[Timer] Starting attempt {attempt + 1}/3 — 30s window...")
        client.publish("lockbox/lock/control", json.dumps({
            "action":        "qr_timeout",
            "session":       session,
            "attempts_left": 3 - attempt
        }))
        start_qr_timer(client, session)


def start_qr_timer(client, session):
    if session in qr_timers:
        qr_timers[session].cancel()
    timer = threading.Timer(30.0, qr_timeout, args=[client, session])
    timer.daemon = True
    timer.start()
    qr_timers[session] = timer
    print(f"[Timer] 30s QR scan window started for session {session}")


def cancel_qr_timer(session):
    if session in qr_timers:
        qr_timers[session].cancel()
        qr_timers.pop(session, None)
        print(f"[Timer] QR timer cancelled for session {session}")


def log_access(userid, method, success, photopath=None):
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute('''
        INSERT INTO accesslog (userid, method, success, photopath)
        VALUES (?, ?, ?, ?)
    ''', (userid, method, success, photopath))
    conn.commit()
    log_id    = cursor.lastrowid
    timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    conn.close()
    push_new_log(log_id, timestamp, userid, method, success)
    if not success:
        send_anomaly_alert(userid, method, timestamp, photopath)


def on_message(client, userdata, msg):
    topic = msg.topic
    data  = json.loads(msg.payload.decode())
    print(f"[{topic}] Received: {data}")

    userid  = None
    success = 0

    if topic == "lockbox/auth/pin":
        userid  = data.get("userid")
        pin     = data.get("pin")
        success = 1 if validate_pin(userid, pin) else 0

    elif topic == "lockbox/auth/rfid":
        rfidcode = data.get("rfidcode").strip("| \t\r\n")
        userid   = validate_rfid(rfidcode)
        success  = 1 if userid else 0

    elif topic == "lockbox/auth/qr":
        codehash = data.get("codehash")
        session  = data.get("session", "default")
        userid   = validate_qr(codehash)
        success  = 1 if userid else 0

        qr_fail_counts[session] = qr_fail_counts.get(session, 0) + 1
        attempt = qr_fail_counts[session]
        print(f"QR attempt {attempt}/3 for session {session}")

        if success:
            for s in list(qr_timers.keys()):
                cancel_qr_timer(s)
            qr_fail_counts.clear()
        else:
            if attempt >= 3:
                qr_fail_counts[session] = 0
                cancel_qr_timer(session)
                print("3 QR attempts used — activating RFID fallback")
                client.publish("lockbox/lock/control", json.dumps({
                    "action": "activate_rfid"
                }))
            else:
                print(f"[Timer] Starting attempt {attempt + 1}/3 — 30s window...")
                start_qr_timer(client, session)

    elif topic == "lockbox/booking/new":
        sync_users_from_firebase()
        email      = data.get("email")
        session    = data.get("session") or data.get("booking_code", "default")
        method     = data.get("method", "rfid").lower()
        slot_start = data.get("slot_start", "")
        slot_end   = data.get("slot_end", "")

        import random
        node2_pin = str(1000 + random.randint(0, 8999)) if method == "pin" else ""

        from datetime import timezone, timedelta
        def utc_to_local(iso_str):
            if not iso_str:
                return ""
            try:
                dt = datetime.fromisoformat(iso_str.replace("Z", "+00:00"))
                return dt.astimezone().replace(tzinfo=None).strftime("%Y-%m-%d %H:%M:%S")
            except Exception:
                return iso_str

        starttime = utc_to_local(slot_start)
        exptime   = utc_to_local(slot_end)

        result = generate_qr(
            email,
            fail_safe_method=method,
            pin=node2_pin,
            starttime=starttime,
            exptime=exptime,
        )
        if result[0] is None:
            print(f"[ERROR] QR generation failed for {email} — user not in DB")
            return
        print(f"QR generated and emailed to {email}")

        if method == "pin" and node2_pin:
            client.publish("lockbox/failsafe/pin", json.dumps({
                "email":     email,
                "pin":       node2_pin,
                "session":   session,
                "starttime": starttime,
                "exptime":   exptime,
            }))
            print(f"[PIN] Sent PIN to Node 4 for {email}: {node2_pin}")

        start_qr_timer(client, session)
        return

    elif topic == "lockbox/rfid/set":
        tags = get_authorized_rfids()
        client.publish("lockbox/rfid/authorized", json.dumps({
            "authorized_tags": tags
        }))
        print(f"[RFID] Sent {len(tags)} authorized tags to Node 4: {tags}")
        return

    elif topic == "lockbox/admin/update_pin":
        userid = data.get("userid")
        pin    = data.get("pin")
        if not userid or not pin:
            print("[ERROR] update_pin: missing userid or pin")
            client.publish("lockbox/admin/status", json.dumps({
                "action": "update_pin",
                "status": "error",
                "reason": "missing userid or pin"
            }))
        elif update_pin_hash(userid, pin):
            print(f"[PIN] Updated PIN for user {userid}")
            client.publish("lockbox/admin/status", json.dumps({
                "action": "update_pin",
                "status": "success",
                "userid": userid
            }))
            sync_users_from_firebase()
        else:
            print(f"[PIN] Failed to update PIN for user {userid}")
            client.publish("lockbox/admin/status", json.dumps({
                "action": "update_pin",
                "status": "fail",
                "userid": userid
            }))
        return

    elif topic == "lockbox/lock/state":
        is_open = data.get("isOpen", False)
        online  = data.get("online", True)
        from firebase_sync import push_lockbox_status
        push_lockbox_status(is_open=is_open, online=online)
        print(f"[Lock] State updated → isOpen={is_open}, online={online}")
        return

    method    = topic.split("/")[-1].upper()
    photopath = data.get("photopath", None)
    log_access(userid, method, success, photopath)

    if success:
        print(f"Access GRANTED via {method} for user {userid}")
        command = {
            "action":     "UNLOCK",
            "duration_s": 5,
            "user_id":    userid,
            "timestamp":  datetime.now().strftime("%Y-%m-%dT%H:%M:%SZ")
        }
        client.publish("lockbox/lock/control", json.dumps(command), qos=2)
        print(f"TX [lockbox/lock/control] → Node 4: {command}")
    else:
        print(f"Access DENIED via {method}")
        command = {
            "action":     "BUZZ",
            "duration_s": 0,
            "user_id":    userid,
            "timestamp":  datetime.now().strftime("%Y-%m-%dT%H:%M:%SZ")
        }
        client.publish("lockbox/lock/control", json.dumps(command), qos=2)
        print(f"TX [lockbox/lock/control] → Node 4: {command}")


client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
client.on_message = on_message
client.connect("localhost", 1883)
client.subscribe([
    ("lockbox/auth/pin",         0),
    ("lockbox/auth/rfid",        0),
    ("lockbox/auth/qr",          0),
    ("lockbox/booking/new",      0),
    ("lockbox/rfid/set",         0),
    ("lockbox/admin/update_pin", 0),
    ("lockbox/lock/state",       0),
])

sync_users_from_firebase()
watch_pending_bookings(client)
watch_new_users()
watch_qr_scans(client)     
start_cleanup_scheduler()

print("Node 1 listening on PIN, RFID, QR, booking, admin PIN, and lock state topics...")
client.loop_forever()