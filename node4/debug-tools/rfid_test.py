#!/usr/bin/env python

import RPi.GPIO as GPIO
from mfrc522 import SimpleMFRC522
import time

# ?? GPIO Setup ????????????????????????????????????????????????????????????????
GPIO.setmode(GPIO.BCM)
GPIO.setwarnings(False)

SOLENOID_PIN = 20
GPIO.setup(SOLENOID_PIN, GPIO.OUT, initial=GPIO.LOW)

reader = SimpleMFRC522()

AUTHORIZED_ID = None  # will be set after first write

def unlock(duration_s=5):
    print(f"[UNLOCK] Opening lock for {duration_s}s")
    GPIO.output(SOLENOID_PIN, GPIO.HIGH)
    time.sleep(duration_s)
    GPIO.output(SOLENOID_PIN, GPIO.LOW)
    print("[LOCK] Relocked")

def write_tag():
    global AUTHORIZED_ID
    print("Place tag to register it as authorized...")
    AUTHORIZED_ID, _ = reader.read()
    AUTHORIZED_ID = str(AUTHORIZED_ID).strip()
    print(f"Tag registered: {AUTHORIZED_ID}")

def read_tag():
    print("Place tag to scan...")
    tag_id, _ = reader.read()
    tag_id = str(tag_id).strip()
    print(f"Scanned: {tag_id}")

    if AUTHORIZED_ID is None:
        print("[WARN] No authorized tag registered yet. Run option 1 first.")
        return

    if tag_id == AUTHORIZED_ID:
        print("[AUTH] Tag matches ? unlocking")
        unlock()
    else:
        print("[DENY] Tag not recognized")

try:
    while True:
        print("\n1. Register tag")
        print("2. Scan tag to unlock")
        print("3. Exit")
        choice = input("Choice: ").strip()

        if choice == "1":
            write_tag()
        elif choice == "2":
            read_tag()
        elif choice == "3":
            break
        else:
            print("Invalid choice")

finally:
    GPIO.output(SOLENOID_PIN, GPIO.LOW)
    GPIO.cleanup()
    print("Exited cleanly")
