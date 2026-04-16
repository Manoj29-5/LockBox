import json
import time
import threading
import gpio_setup as gpio

lock_timer = None

def unlock(duration_s, user_id, client, topic_pub):
    global lock_timer
    if lock_timer is not None:
        lock_timer.cancel()

    print(f"[UNLOCK] Opening lock for {duration_s}s (user_id={user_id})")
    gpio.solenoid_on()
    gpio.beep_once()
    gpio.flash_green()

    def relock():
        if gpio._shutdown:
            return
        print("[RELOCK] Auto-relocking")
        gpio.solenoid_off()
        if client:
            client.publish(topic_pub, json.dumps({
                "action"   : "RELOCK",
                "user_id"  : user_id,
                "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
            }), qos=1)

    lock_timer = threading.Timer(duration_s, relock)
    lock_timer.start()

def lock():
    global lock_timer
    if lock_timer is not None:
        lock_timer.cancel()
    print("[LOCK] Locking immediately")
    gpio.solenoid_off()
    gpio.beep_once()

def buzz():
    print("[BUZZ] Unauthorized - sounding alarm")
    gpio.flash_red()
    gpio.alarm()