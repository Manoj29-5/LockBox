import unittest
from datetime import datetime, timezone
from mqtt_client import publish_booking
from mqtt_client import connect_mqtt
import paho.mqtt.client as mqtt


class TestMQTTClient(unittest.TestCase):

    def test_publish_booking(self):
        connected = connect_mqtt()
        self.assertTrue(connected)
        result = publish_booking(
            user_id='USER123',
            email='wenxuan@test.com',
            name='Wenxuan',
            slot_start=datetime(2026, 3, 12, 8, 0, 0, tzinfo=timezone.utc),
            slot_end=datetime(2026, 3, 12, 9, 0, 0, tzinfo=timezone.utc)
        )
        self.assertTrue(result)


if __name__ == '__main__':
    unittest.main(verbosity=2)
