import sqlite3
import qrcode
import hashlib
import smtplib
import os
from email.mime.multipart import MIMEMultipart
from datetime import datetime, timedelta, timezone
from email.mime.base import MIMEBase
from email.mime.text import MIMEText
from email import encoders
from firebase_sync import push_new_qr, sanitize_key

DB = "lockbox.db"

SENDER_EMAIL    = "ktm2952001@gmail.com"
SENDER_PASSWORD = "fvkg rlpd syfh wzjf"

def get_smtp_settings(email):
    domain = email.split("@")[-1].lower()
    settings = {
        "gmail.com":   ("smtp.gmail.com", 465, "ssl"),
        "yahoo.com":   ("smtp.mail.yahoo.com", 465, "ssl"),
        "outlook.com": ("smtp.office365.com", 587, "tls"),
        "hotmail.com": ("smtp.office365.com", 587, "tls"),
        "live.com":    ("smtp.office365.com", 587, "tls"),
        "icloud.com":  ("smtp.mail.me.com", 587, "tls"),
    }
    return settings.get(domain, ("smtp.gmail.com", 465, "ssl"))

def generate_qr(email, starttime=None, exptime=None,
                duration_hours=2, fail_safe_method="rfid", pin=""):
    """
    Generate a QR code for the given email.
    If starttime/exptime are provided (from the Flutter booking),
    use them directly. Otherwise fall back to now + duration_hours.
    """
    now = datetime.now()

    conn = sqlite3.connect(DB)
    cursor = conn.cursor()
    cursor.execute("SELECT id FROM users WHERE email = ?", (email,))
    row = cursor.fetchone()
    conn.close()

    if not row:
        print(f"[ERROR] No user found for email: {email}")
        return None, None

    userid = row[0]

    raw      = f"{email}-{now.isoformat()}"
    codehash = hashlib.sha256(raw.encode()).hexdigest()

    if not starttime:
        starttime = now.strftime("%Y-%m-%d %H:%M:%S")
    if not exptime:
        exptime = (now + timedelta(hours=duration_hours)).strftime("%Y-%m-%d %H:%M:%S")

    conn = sqlite3.connect(DB)
    cursor = conn.cursor()
    cursor.execute('''
        INSERT INTO qrcodes (codehash, userid, starttime, exptime)
        VALUES (?, ?, ?, ?)
    ''', (codehash, userid, starttime, exptime))
    conn.commit()
    conn.close()

    push_new_qr(email, codehash, starttime, exptime,
                fail_safe_method=fail_safe_method, pin=pin)

    safe_name = sanitize_key(email)
    filepath  = os.path.join("QR_Code_Generation",
                             f"qr_{safe_name}_{int(now.timestamp())}.png")
    img = qrcode.make(codehash)
    img.save(filepath)
    print(f"QR code saved: {filepath}")
    print(f"  Start: {starttime}")
    print(f"  Expiry: {exptime}")

    send_qr_email(email, filepath, starttime, exptime)
    return codehash, filepath


def send_qr_email(recipient, filepath, starttime, exptime):
    msg = MIMEMultipart()
    msg["From"]    = SENDER_EMAIL
    msg["To"]      = recipient
    msg["Subject"] = "Your Lockbox QR Code"

    try:
        start_fmt = datetime.strptime(starttime, "%Y-%m-%d %H:%M:%S") \
                            .strftime("%A, %B %d at %I:%M %p")
        exp_fmt   = datetime.strptime(exptime, "%Y-%m-%d %H:%M:%S") \
                            .strftime("%I:%M %p")
        body = (f"Your QR code for your property viewing is attached.\n\n"
                f"Slot: {start_fmt} – {exp_fmt}\n\n"
                f"Present this QR code at the lockbox to retrieve the key.\n"
                f"The code is only valid during your booked time slot.")
    except Exception:
        body = f"Your QR code is attached. Valid from {starttime} until {exptime}."

    msg.attach(MIMEText(body, "plain"))

    with open(filepath, "rb") as f:
        part = MIMEBase("application", "octet-stream")
        part.set_payload(f.read())
        encoders.encode_base64(part)
        part.add_header("Content-Disposition",
                        f"attachment; filename={os.path.basename(filepath)}")
        msg.attach(part)

    smtp_host, smtp_port, smtp_type = get_smtp_settings(SENDER_EMAIL)

    if smtp_type == "ssl":
        with smtplib.SMTP_SSL(smtp_host, smtp_port) as server:
            server.login(SENDER_EMAIL, SENDER_PASSWORD)
            server.sendmail(SENDER_EMAIL, recipient, msg.as_string())
    else:
        with smtplib.SMTP(smtp_host, smtp_port) as server:
            server.starttls()
            server.login(SENDER_EMAIL, SENDER_PASSWORD)
            server.sendmail(SENDER_EMAIL, recipient, msg.as_string())

    print(f"QR email sent to {recipient}")