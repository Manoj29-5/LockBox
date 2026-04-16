import json
import time
import pigpio
import gpio_setup as gpio

IR_CODES = {
    0x00FF6897: '0',
    0x00FF30CF: '1',
    0x00FF18E7: '2',
    0x00FF7A85: '3',
    0x00FF10EF: '4',
    0x00FF38C7: '5',
    0x00FF5AA5: '6',
    0x00FF42BD: '7',
    0x00FF4AB5: '8',
    0x00FF52AD: '9',
    0x00FF9867: 'EQ',
    0x00FFB04F: 'ST',  # ST/REPT - same as EQ (confirm)
}

_ir_pin_buffer  = []
_ir_last_time   = 0
_ir_pulses      = []
_ir_edge_time   = 0

PIN_DIGITS_FILE  = "./debug-tools/authorized_pins.json"
_authorized_pins = set()

# Injected by actuator_logic before IR listener starts
_mqtt_client = None
_unlock_fn   = None
_buzz_fn     = None

def set_callbacks(mqtt_client, unlock_fn, buzz_fn):
    global _mqtt_client, _unlock_fn, _buzz_fn
    _mqtt_client = mqtt_client
    _unlock_fn   = unlock_fn
    _buzz_fn     = buzz_fn

def save_pins():
    try:
        with open(PIN_DIGITS_FILE, 'w') as f:
            json.dump(list(_authorized_pins), f)
        print(f"[PIN] Pins saved to {PIN_DIGITS_FILE}")
    except Exception as e:
        print(f"[PIN] Failed to save pins: {e}")

def load_pins():
    try:
        with open(PIN_DIGITS_FILE, 'r') as f:
            pins = json.load(f)
            _authorized_pins.update(str(p).strip() for p in pins)
        print(f"[PIN] Loaded {len(_authorized_pins)} PIN(s) from {PIN_DIGITS_FILE}")
    except FileNotFoundError:
        print("[PIN] No saved pins file found, starting fresh")
    except Exception as e:
        print(f"[PIN] Failed to load pins: {e}")

def decode_nec(pulses):
    if len(pulses) < 68:
        return None
    if not (8000 < pulses[1] < 10000):
        return None
    if not (4000 < pulses[2] < 5000):
        return None
    bits = []
    i = 3
    while i + 1 < len(pulses) and len(bits) < 32:
        space = pulses[i + 1]
        bits.append(1 if space > 1000 else 0)
        i += 2
    if len(bits) != 32:
        return None
    code = 0
    for b in bits:
        code = (code << 1) | b
    return code

def ir_callback(gpio_pin, level, tick):
    global _ir_pulses, _ir_edge_time, _ir_pin_buffer, _ir_last_time

    if gpio._shutdown:
        return

    now = pigpio.tickDiff(_ir_edge_time, tick)
    _ir_edge_time = tick

    if level == pigpio.TIMEOUT:
        if len(_ir_pulses) > 4:
            code = decode_nec(_ir_pulses)
            if code and code in IR_CODES:
                key   = IR_CODES[code]
                now_s = time.time()
                if now_s - _ir_last_time < 0.3:
                    _ir_pulses = []
                    return
                _ir_last_time = now_s
                handle_ir_key(key)
        _ir_pulses = []
    else:
        _ir_pulses.append(now)

def handle_ir_key(key):
    global _ir_pin_buffer
    if key in ('EQ', 'ST'):
        entered = ''.join(_ir_pin_buffer)
        print(f"[IR] PIN entered: {entered}")
        _ir_pin_buffer = []
        if entered in _authorized_pins:
            print("[IR] PIN authorized - unlocking")
            _unlock_fn(1, None, _mqtt_client)
        else:
            print("[IR] PIN unauthorized")
            _buzz_fn()
    elif key.isdigit():
        _ir_pin_buffer.append(key)
        print(f"[IR] Digit: {key} | Buffer: {''.join(_ir_pin_buffer)}")
        if len(_ir_pin_buffer) > 4:
            print("[IR] Buffer overflow - clearing")
            _ir_pin_buffer = []