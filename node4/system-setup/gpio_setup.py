import time
import threading
import RPi.GPIO as GPIO
from sense_hat import SenseHat

SOLENOID_PIN = 21
BUZZER_PIN   = 26
IR_PIN       = 12

GPIO.setmode(GPIO.BCM)
GPIO.setwarnings(False)
GPIO.setup(SOLENOID_PIN, GPIO.OUT, initial=GPIO.LOW)
GPIO.setup(BUZZER_PIN,   GPIO.OUT, initial=GPIO.LOW)

_buzzer_pwm = GPIO.PWM(BUZZER_PIN, 300)
_shutdown    = False

sense = SenseHat()
sense.clear()

def flash_green():
    def _flash():
        sense.clear(0, 255, 0)
        time.sleep(1)
        sense.clear()
    threading.Thread(target=_flash, daemon=True).start()

def flash_red():
    def _flash():
        sense.clear(255, 0, 0)
        time.sleep(1)
        sense.clear()
    threading.Thread(target=_flash, daemon=True).start()

def beep_once():
    def _beep():
        if _shutdown:
            return
        _buzzer_pwm.ChangeFrequency(300)
        _buzzer_pwm.start(30)
        time.sleep(0.1)
        _buzzer_pwm.stop()
        if not _shutdown:
            GPIO.output(BUZZER_PIN, GPIO.LOW)
    threading.Thread(target=_beep, daemon=True).start()

def alarm():
    def _alarm():
        for _ in range(3):
            if _shutdown:
                return
            _buzzer_pwm.start(30)
            _buzzer_pwm.ChangeFrequency(1000)
            time.sleep(0.4)
            if _shutdown:
                return
            _buzzer_pwm.ChangeFrequency(300)
            time.sleep(0.4)
        if not _shutdown:
            _buzzer_pwm.stop()
            GPIO.output(BUZZER_PIN, GPIO.LOW)
    threading.Thread(target=_alarm, daemon=True).start()

def shutdownSound():
    try:
        _buzzer_pwm.start(50)
        _buzzer_pwm.ChangeFrequency(1000)
        time.sleep(0.1)
        _buzzer_pwm.ChangeFrequency(400)
        time.sleep(0.2)
        _buzzer_pwm.stop()
        GPIO.output(BUZZER_PIN, GPIO.LOW)
    except Exception:
        pass

def solenoid_on():
    GPIO.output(SOLENOID_PIN, GPIO.HIGH)

def solenoid_off():
    GPIO.output(SOLENOID_PIN, GPIO.LOW)