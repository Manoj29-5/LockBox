import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.mime.base import MIMEBase
from email import encoders
import os

SENDER_EMAIL    = "ktm2952001@gmail.com"
SENDER_PASSWORD = "fvkg rlpd syfh wzjf"
OWNER_EMAIL     = "ktm2952002@gmail.com"  

def send_anomaly_alert(userid, method, timestamp, photopath=None):
    msg = MIMEMultipart()
    msg["From"]    = SENDER_EMAIL
    msg["To"]      = OWNER_EMAIL
    msg["Subject"] = " Lockbox: Failed Access Attempt Detected"

    body = f"""
Warning: A failed access attempt was detected.

Details:
- User ID:   {userid if userid else 'Unknown'}
- Method:    {method}
- Time:      {timestamp}
- Photo:     {'Attached' if photopath else 'Not available'}

Please review your access logs.
    """
    msg.attach(MIMEText(body, "plain"))

    # Attach photo if Node 3 sent one
    if photopath and os.path.exists(photopath):
        with open(photopath, "rb") as f:
            part = MIMEBase("application", "octet-stream")
            part.set_payload(f.read())
            encoders.encode_base64(part)
            part.add_header("Content-Disposition", f"attachment; filename={os.path.basename(photopath)}")
            msg.attach(part)

    with smtplib.SMTP_SSL("smtp.gmail.com", 465) as server:
        server.login(SENDER_EMAIL, SENDER_PASSWORD)
        server.sendmail(SENDER_EMAIL, OWNER_EMAIL, msg.as_string())
        print(f" Anomaly alert sent to {OWNER_EMAIL}")
