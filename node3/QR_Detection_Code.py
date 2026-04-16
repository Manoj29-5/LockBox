from sense_hat import SenseHat
import time
import cv2
from picamera2 import Picamera2
import json
from datetime import datetime, timezone
import requests
import paho.mqtt.client as mqtt

cam = Picamera2()

sense = SenseHat()
sense.clear()

#--------------
#Setup
#--------------


client = mqtt.Client()
client.connect("172.17.144.248", 1883)

db_url = "https://lockbox-f7759-default-rtdb.firebaseio.com"

def push_qr(qr_value:str): #Create JSON payload and return it.
    payload = {
        "code_hash": qr_value.strip(),
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "source": "Raspberry Pi Node 3"
        }
    url = f"{db_url.rstrip('/')}/qr_scans.json"
    r = requests.post(url, json=payload, timeout = 5)
    r.raise_for_status()
    return r.json()


def main():
    #configure cam with basic resolution
    config = cam.create_preview_configuration(
            main = {"size": (640, 480), "format": "RGB888"}
    )
    cam.configure(config)
    cam.start()
    time.sleep(0.2)
    
    detector = cv2.QRCodeDetector() #Use QR code function
    last_data = None
    last_time = 0
    
    scan_message = "Scanning...(Ctrl+C to stop)"
    
    #Dislay message on SenseHat just in case
    i = 1
    while i > 0:
        i = i -1
        sense.show_message(
            scan_message,
            scroll_speed = 0.1,
            text_colour = [0,100,100],
            back_colour = [0,0,0]
        )
    time.sleep(1.5)
    
    sense.clear()

    print("Scanning...(Ctrl+C to stop)")
        
    try: #Do the scan
        while True:
            frame = cam.capture_array()
            
            data, points, _ =  detector.detectAndDecode(frame)
            
            #If QR code recognized
            
            if points is not None:
                pts = points.astype(int).reshape(-1, 2)
                cv2.polylines(frame, [pts], True, (0, 255, 0), 2) #Make green line
            
            if data:
                is_hex = all(c in "123456789abcdefABCDEF" for c in data) #Check if value is a hex or hash rather
                                                                         #likely useless for the time being
                
                cv2.putText(frame, data[:40], (10,30),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 0), 2)
    
                now = time.time()
                if data != last_data or (now - last_time) > 2:
                    print("Decoded:", data)
                    print("Length:", len(data))
                    #print("Hash?:", is_hex) #also useless for the time being
                    result = push_qr(data) #push to firebase
                    print("Uploaded:", data, "key:", result.get("name"))
                    
                    client.publish( #publish to Node 1 through MQTT
                        "lockbox/auth/qr",
                        json.dumps({
                            "codehash": data.strip(),
                            "timestamp": datetime.now(timezone.utc).isoformat(),
                            "node": "node3"
                            }),
                        qos=1
                    )
                    
                    last_data = data
                    last_time = now
                        
            cv2.imshow("QR Scanner", cv2.cvtColor(frame, cv2.COLOR_RGB2BGR)) #Show camera preview
            if cv2.waitKey(1) & 0xFF == ord('q'):
                break
            
    except KeyboardInterrupt:
        pass
    finally:
        cam.stop()
        cv2.destroyAllWindows()
        sense.clear()
        
if __name__ == "__main__":
    main()
