import time
import threading
import pigpio
import paho.mqtt.client as mqtt
import RPi.GPIO as GPIO

import sys
sys.path.append('./system-setup')

import gpio_setup    as gpio
import solenoid_setup as solenoid
import keypad_setup  as keypad
import rfid_setup    as rfid
import mqtt_setup    as mq

def main():
    # Start pigpio for IR listener
    pi = pigpio.pi()
    if not pi.connected:
        print("[IR] pigpiod not running - start with: sudo pigpiod")
        exit(1)

    # Create MQTT client
    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=mq.CLIENT_ID,
        clean_session=False
    )
    client.on_connect    = mq.on_connect
    client.on_message    = mq.on_message
    client.on_disconnect = mq.on_disconnect
    client.reconnect_delay_set(min_delay=1, max_delay=30)

    # Wire unlock/lock/buzz into solenoid module (needs topic_pub)
    def unlock(duration_s, user_id, c):
        solenoid.unlock(duration_s, user_id, c, mq.TOPIC_PUB)

    def lock():
        solenoid.lock()

    def buzz():
        solenoid.buzz()

    # Inject callbacks into mqtt_setup and keypad_setup
    mq.set_callbacks(unlock, lock, buzz)
    keypad.set_callbacks(client, unlock, buzz)

    # Start IR listener
    ir_cb = pi.callback(gpio.IR_PIN, pigpio.EITHER_EDGE, keypad.ir_callback)
    pi.set_watchdog(gpio.IR_PIN, 10)
    print(f"[IR] Listening on GPIO {gpio.IR_PIN}")

    # Load persisted credentials
    rfid.load_tags()
    keypad.load_pins()

    # Connect to MQTT broker
    print(f"[INIT] Connecting to MQTT broker at {mq.BROKER_IP}:{mq.BROKER_PORT}...")
    client.connect(mq.BROKER_IP, mq.BROKER_PORT, keepalive=60)

    # Start RFID poll loop
    threading.Thread(
        target=rfid.rfid_poll_loop,
        args=(client, mq.TOPIC_RFID_SCAN, mq.BROKER_IP == "localhost", unlock, buzz),
        daemon=True
    ).start()

    try:
        client.loop_forever()
    except KeyboardInterrupt:
        print("\n[SHUTDOWN] Interrupted by user")
    finally:
        gpio._shutdown = True
        if solenoid.lock_timer is not None:
            solenoid.lock_timer.cancel()
        time.sleep(0.2)
        gpio.solenoid_off()
        gpio.shutdownSound()
        gpio.sense.clear()
        ir_cb.cancel()
        pi.set_watchdog(gpio.IR_PIN, 0)
        pi.stop()
        GPIO.cleanup()
        client.disconnect()
        print("[SHUTDOWN] Clean exit")

if __name__ == "__main__":
    main()