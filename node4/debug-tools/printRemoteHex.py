import pigpio
import time

IR_PIN = 12

pi = pigpio.pi()
if not pi.connected:
    print("pigpiod not running — start with: sudo pigpiod")
    exit(1)

pi.set_mode(IR_PIN, pigpio.INPUT)

_pulses    = []
_last_tick = 0
_started   = False   # ignore first gap (boot tick garbage)

def decode(pulses):
    # pulses[0] = garbage initial gap, skip it
    # pulses[1] = 9ms header mark
    # pulses[2] = 4.5ms header space
    # pulses[3..] = alternating mark/space for 32 bits
    if len(pulses) < 68:
        return

    # Verify header
    header_mark  = pulses[1]
    header_space = pulses[2]
    if not (8000 < header_mark < 10000):
        print(f"  Bad header mark: {header_mark}us")
        return
    if not (4000 < header_space < 5000):
        print(f"  Bad header space: {header_space}us")
        return

    # Decode 32 bits starting at index 3
    bits = []
    i = 3
    while i + 1 < len(pulses) and len(bits) < 32:
        space = pulses[i + 1]
        bits.append(1 if space > 1000 else 0)
        i += 2

    if len(bits) == 32:
        value = 0
        for b in bits:
            value = (value << 1) | b
        print(f"  --> 0x{value:08X}")
    else:
        print(f"  Got {len(bits)} bits, expected 32")

def rx(gpio, level, tick):
    global _pulses, _last_tick, _started

    if level == pigpio.TIMEOUT:
        if len(_pulses) > 4:
            decode(_pulses)
        _pulses = []
        _started = False
        return

    gap = pigpio.tickDiff(_last_tick, tick)
    _last_tick = tick
    _pulses.append(gap)

cb = pi.callback(IR_PIN, pigpio.EITHER_EDGE, rx)
pi.set_watchdog(IR_PIN, 100)

print("Listening on GPIO 12 — press remote buttons (Ctrl+C to quit)")
try:
    while True:
        time.sleep(1)
except KeyboardInterrupt:
    pass

cb.cancel()
pi.set_watchdog(IR_PIN, 0)
pi.stop()
print("Done")