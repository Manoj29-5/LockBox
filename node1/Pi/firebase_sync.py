import sqlite3
import json
import bcrypt
import firebase_admin
from firebase_admin import credentials, db, auth
from datetime import datetime


DB = "lockbox.db"


if not firebase_admin._apps:
    cred = credentials.Certificate("firebase_key.json")
    firebase_admin.initialize_app(cred, {
        "databaseURL": "https://lockbox-f7759-default-rtdb.firebaseio.com/"
    })


def sanitize_key(email: str) -> str:
    return email.replace(".", ",").replace("@", "_at_")


def sync_users():
    conn = sqlite3.connect(DB)
    cursor = conn.cursor()
    cursor.execute("SELECT id, name, email, rfidcode FROM users")
    rows = cursor.fetchall()
    conn.close()
    ref = db.reference("users")
    for row in rows:
        ref.child(str(row[0])).set({
            "name": row[1], "email": row[2], "rfidcode": row[3]
        })
    print(f"Synced {len(rows)} users to Firebase.")


def sync_accesslog():
    conn = sqlite3.connect(DB)
    cursor = conn.cursor()
    cursor.execute("SELECT id, timestamp, userid, method, success FROM accesslog")
    rows = cursor.fetchall()
    conn.close()
    ref = db.reference("accesslog")
    for row in rows:
        ref.child(str(row[0])).set({
            "timestamp": row[1], "userid": row[2],
            "method": row[3], "success": row[4]
        })
    print(f"Synced {len(rows)} access logs to Firebase.")


def sync_users_from_firebase():
    ref = db.reference("users")
    users = ref.get()
    if not users:
        print("No users found in Firebase.")
        return
    conn = sqlite3.connect(DB)
    cursor = conn.cursor()
    for userid, data in users.items():
        plain_pin = data.get("pin")
        if plain_pin:
            pinhash = bcrypt.hashpw(str(plain_pin).encode(), bcrypt.gensalt()).decode()
        else:
            pinhash = data.get("pinhash")
        cursor.execute('''
            INSERT OR IGNORE INTO users (id, name, email, rfidcode, pinhash)
            VALUES (?, ?, ?, ?, ?)
        ''', (userid, data.get("name"), data.get("email"),
              data.get("rfidcode"), pinhash))
    conn.commit()
    conn.close()
    print(f"Synced {len(users)} users from Firebase → SQLite.")


def push_user(userid, name, email):
    ref = db.reference(f"users/{userid}")
    ref.set({"name": name, "email": email})


def push_new_log(log_id, timestamp, userid, method, success):
    ref = db.reference(f"accesslog/{log_id}")
    ref.set({
        "timestamp": timestamp, "userid": userid,
        "method": method, "success": success
    })
    print(f"Pushed log {log_id} to Firebase.")


def push_new_qr(email, codehash, starttime, exptime,
                fail_safe_method="rfid", pin=""):
    safe_key = sanitize_key(email)
    ref = db.reference(f"qrcodes/{safe_key}")
    ref.push({
        "codehash":       codehash,
        "starttime":      starttime,
        "exptime":        exptime,
        "email":          email,
        "used":           False,
        "failSafeMethod": fail_safe_method,
        "pin":            pin,
    })
    print(f"Pushed QR for {email} (key: {safe_key}) to Firebase.")


def push_lockbox_status(is_open: bool, online: bool = True):
    ref = db.reference("lockbox_status")
    ref.set({
        "isOpen":    is_open,
        "online":    online,
        "updatedAt": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    })
    print(f"[Firebase] lockbox_status updated → isOpen={is_open}, online={online}")


def push_user_to_firebase_auth(email, password, name):
    try:
        existing = auth.get_user_by_email(email)
        print(f"[Firebase Auth] User already exists: {existing.uid}")
        return existing.uid
    except auth.UserNotFoundError:
        user = auth.create_user(
            email=email,
            password=password,
            display_name=name
        )
        print(f"[Firebase Auth] Created auth user: {user.uid}")
        return user.uid
    except Exception as e:
        print(f"[Firebase Auth] Error creating user: {e}")
        return None


def watch_new_users():
    def listener(event):
        data = event.data
        if not isinstance(data, dict):
            return
        email    = data.get("email")
        password = data.get("password", "")
        name     = data.get("name", "User")
        if email and password:
            print(f"[Firebase] New user from Node 2: {email}")
            push_user_to_firebase_auth(email, password, name)

    db.reference("users").listen(listener)
    print("[Firebase] Watching users/ for new Node 2 registrations...")


def watch_pending_bookings(mqtt_client=None):
    """Watch pending_bookings/ for Flutter app bookings."""
    def listener(event):
        data = event.data
        if not isinstance(data, dict):
            return

        email  = data.get("email")
        status = data.get("status")
        if status != "pending" or not email:
            return

        print(f"[Firebase] New Flutter booking detected for {email}")

        fail_safe_method = data.get("failSafeMethod", "rfid")
        pin              = data.get("pin", "")
        starttime        = data.get("starttime")
        exptime          = data.get("exptime")

        if starttime: print(f"  Slot start: {starttime}")
        if exptime:   print(f"  Slot end:   {exptime}")

        push_id     = event.path.strip("/")
        booking_ref = db.reference(f"pending_bookings/{push_id}")
        booking_ref.update({"status": "processing"})

        sync_users_from_firebase()

        from qr_generator import generate_qr
        result = generate_qr(
            email,
            starttime=starttime,
            exptime=exptime,
            fail_safe_method=fail_safe_method,
            pin=pin,
        )

        if result[0] is None:
            print(f"[ERROR] QR generation failed for {email} — user not found in SQLite")
            booking_ref.update({"status": "failed"})
            return

        print(f"[Firebase] QR generated and emailed to {email}")
        booking_ref.update({"status": "done"})

        # Notify Node 4 of the PIN if needed
        if fail_safe_method == "pin" and pin and mqtt_client:
            mqtt_client.publish("lockbox/failsafe/pin", json.dumps({
                "email":     email,
                "pin":       pin,
                "starttime": starttime or "",
                "exptime":   exptime or "",
            }))
            print(f"[PIN] Sent PIN to Node 4 for {email}: {pin}")

    db.reference("pending_bookings").listen(listener)
    print("[Firebase] Watching pending_bookings/ for Flutter app bookings...")


def watch_qr_scans(mqtt_client):
    """
    Watch qr_scans/ in Firebase — Node 3 writes here when it scans a QR.
    Node 1 validates the codehash against SQLite and sends UNLOCK or BUZZ.
    """
    processed = set() 

    def listener(event):
        data = event.data
        if not isinstance(data, dict):
            return

        codehash = data.get("codehash")
        if not codehash:
            return

        scan_id = event.path.strip("/")
        if scan_id in processed:
            return
        processed.add(scan_id)

        print(f"[Firebase] QR scan received: {codehash[:16]}...")

        conn = sqlite3.connect(DB)
        cursor = conn.cursor()
        cursor.execute('''
            SELECT userid FROM qrcodes
            WHERE codehash = ?
            AND exptime > datetime('now', 'localtime')
            AND used = 0
        ''', (codehash,))
        row = cursor.fetchone()
        if row:
            cursor.execute(
                "UPDATE qrcodes SET used = 1 WHERE codehash = ?", (codehash,))
            conn.commit()
        conn.close()

        userid  = row[0] if row else None
        success = 1 if userid else 0
        timestamp = datetime.now().strftime("%Y-%m-%dT%H:%M:%SZ")

        if success:
            print(f"[Firebase] QR GRANTED for user {userid}")
            mqtt_client.publish("lockbox/lock/control", json.dumps({
                "action":     "UNLOCK",
                "duration_s": 5,
                "user_id":    userid,
                "timestamp":  timestamp,
            }))
        else:
            print(f"[Firebase] QR DENIED — invalid or expired codehash")
            mqtt_client.publish("lockbox/lock/control", json.dumps({
                "action":     "BUZZ",
                "duration_s": 0,
                "user_id":    None,
                "timestamp":  timestamp,
            }))

        # Log the access attempt
        from firebase_sync import push_new_log
        conn = sqlite3.connect(DB)
        cursor = conn.cursor()
        cursor.execute('''
            INSERT INTO accesslog (userid, method, success)
            VALUES (?, ?, ?)
        ''', (userid, "QR", success))
        conn.commit()
        log_id = cursor.lastrowid
        conn.close()
        push_new_log(log_id, datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
                     userid, "QR", success)

    db.reference("qr_scans").listen(listener)
    print("[Firebase] Watching qr_scans/ for Node 3 QR scan events...")