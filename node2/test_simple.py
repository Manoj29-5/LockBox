# test_simple.py

from mqtt_client import publish_booking
from datetime import datetime, timezone, timedelta

print("Testing MQTT connection...")
success = publish_booking(
    user_id="TEST123",
    email="test@example.com",
    name="Test User",
    slot_start=datetime.now(timezone.utc),
    slot_end=datetime.now(timezone.utc) + timedelta(hours=1)
)
print(f"Success: {success}")
