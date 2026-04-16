from sense_hat import SenseHat
import time
import cv2
from picamera2 import Picamera2
import json
from datetime import datetime, timezone
import requests
import paho.mqtt.client as mqtt
from face_rec_integration import compare_face

cam = Picamera2()

sense = SenseHat()
sense.clear()

#-------------------------------------
# MQTT setup along with firebase setup
#-------------------------------------


client = mqtt.Client()
client.connect("localhost", 1883)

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

def MQTT_auth_method(method: str, frame=None):
    
    #try to setup face recognition later
        
     if method == "FACE":
            matched, name = compare_face(frame)
            client.publish(
                "lockbox/auth/face",
                json.dumps({
                    "auth_method": "FACE",
                    "matched": matched,
                    "name": name,
                    "timestamp": datetime.now(timezone.utc).isoformat(),
                    "source": "node3"
                }),
                qos=1
            )

        
    elif method == "RFID":
        client.publish(
            "lockbox/auth/rfid",
            json.dumps({
                "auth_method": method,
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "Source": "node3"
            }),
            qos=1
        )
    elif method == "PIN":
        client.publish(
            "lockbox/auth/pin",
            json.dumps({
                "auth_method": method,
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "Source": "node3"
            })
            qos=1
        )

# ------------------
# Setup YOLO Configs
# ------------------

YOLO_PATH = "yolov5s.onnx"
YOLO_RES = (640, 480) #Keep same resolution as pi camera preview
CONF_THRESH = 0.5 #Confidence threshold, the lower the number the stricter it is. So likely less false positives.
#Keep CONF_THRESH at 0.5 as neutral
NMS_THRESH = 0.4 #Non Max Suppression threshold, removes duplicate boxes that show up on object detections.
#Keep NMS_THRESH at 0.4 for non aggressive suppresion

COCO_CLASSES = [
    'person', 'bicycle', 'car', 'motorcycle', 'airplane', 'bus', 'train', 'truck', 'boat',
    'traffic light', 'fire hydrant', 'stop sign', 'parking meter', 'bench', 'bird', 'cat',
    'dog', 'horse', 'sheep', 'cow', 'elephant', 'bear', 'zebra', 'giraffe', 'backpack',
    'umbrella', 'handbag', 'tie', 'suitcase', 'frisbee', 'skis', 'snowboard', 'sports ball',
    'kite', 'baseball bat', 'baseball glove', 'skateboard', 'surfboard', 'tennis racket',
    'bottle', 'wine glass', 'cup', 'fork', 'knife', 'spoon', 'bowl', 'banana', 'apple',
    'sandwich', 'orange', 'broccoli', 'carrot', 'hot dog', 'pizza', 'donut', 'cake', 'chair',
    'couch', 'potted plant', 'bed', 'dining table', 'toilet', 'tv', 'laptop', 'mouse',
    'remote', 'keyboard', 'cell phone', 'microwave', 'oven', 'toaster', 'sink',
    'refrigerator', 'book', 'clock', 'vase', 'scissors', 'teddy bear', 'hair drier',
    'toothbrush'
]

net = cv2.dnn.readNet(YOLO_PATH) #return network architecture along with weights

def run_yolo(frame_bgr):
    #do all configs and definitions here to let yolo run its course
    
    h, w = frame_bgr.shape(: 2) #get heigh and width from .shape 
    blob = cv2.dnn.blobFromImage(frame_bgr, 1/255:0, YOLO_RES, swapRB = True, crop = True)
    net.setInput(blob) #set blob image type as input for the network architecture variable
    outputs = net.forward() #run the network 
    
    boxes = []
    confidences = []
    class_ids = []
    
    for det in outputs[0]:
        conf = float(det[4])
        if conf < CONF_THRESH: #throw away unconfident matches
            continue
        scores = det[5:]
        class_id = int(np.argmax(scores))
        score = float(scores[class_id])
        if score < CONF_THRESH:
            continue

        #Convert box coordinates to pixel coordinates
        cx, cy, bw, bh = det[0:4]   
        x1 = int((cx - bw / 2) * w)
        y1 = int((cy - bh / 2) * h)
        x2 = int((cx + bw / 2) * w)
        y2 = int((cy + bh / 2) * h)

        boxes.append([x1, y1, x2 - x1, y2 - y1])
        confidences.append(score)
        class_ids.append(class_id)
        
        idxs = cv2.dnn.NMSBoxes(boxes, confidences, CONF_THRESH, NMS_THRESH)

        detections = []
        if len(idxs) > 0:
            for i in idxs.flatten():
                x, y, w_box, h_box = boxes[i]
                detections.append(
                    (class_ids[i], confidences[i], x, y, x + w_box, y + h_box)
                )
        return detections
    
def decide_auth_method(detections):
    names = set()
    for class_id, conf, x1, y1, x2, y2 in detections:
        if 0 <= class_id < len(CLASS_NAMES):
            names.add(CLASS_NAMES[class_id].lower())
        
    if "person" in names:
        return "FACE"
    elif "phone" in names:
        return "RFID"
    elif "remote" in names:
        return "PIN"
    

def main():
    #configure cam with basic resolution
    config = cam.create_preview_configuration(
            main = {"size": (320, 240), "format": "RGB888"}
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
            frame_bgr = cv2.cvtColor(frame, cv2.COLOR_RGB2BGR)
            
            detections =- run_yolo(frame_bgr)
            auth_method = decide_auth_method(detections)
                
            for class_id, conf, x1, y1, x2, y2 in detections:
                label = (
                    CLASS_NAMES[class_id]
                    if 0 <= class_id < len(CLASS_NAMES)
                    else str(class_id)
                )
                cv2.rectangle(frame_bgr, (x1, y1), (x2, y2), (255, 0, 0), 2)
                cv2.putText(
                    frame_bgr,
                    f"{label} {conf:.2f}",
                    (x1, y1 - 5),
                    cv2.FONT_HERSHEY_SIMPLEX,
                    0.5,
                    (255, 0, 0),
                    1
                )

            if auth_method == "FACE":
                publish_auth_method("FACE")
            else if auth_method == "RFID":
                publish_auth_method == "RFID"
            else if auth_method == "PIN":
                publish_auth_method == "PIN"
            
            #Original QR code detection preserved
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
                        
            cv2.imshow("QR Scanner + YOLO Object Detection ", frame_bgr) #Show camera preview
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

