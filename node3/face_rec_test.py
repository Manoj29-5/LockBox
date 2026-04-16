import cv2
import face_recognition
from picamera2 import Picamera2
import time

# ---- 1. Load known face(s) from images ----
known_image = face_recognition.load_image_file("photo.png")
known_encoding = face_recognition.face_encodings(known_image)[0]
known_encodings = [known_encoding]
known_names = ["Known Person"]  # change to the real name

# ---- 2. Set up the Pi camera ----
picam2 = Picamera2()
config = picam2.create_preview_configuration(
    main={"format": "RGB888", "size": (320, 240)}  # small = faster, could try 720p later
)
picam2.configure(config)
picam2.start()
time.sleep(2)  # let camera warm up

print("Starting camera, press q in the window to quit")

while True:
    # Grab a frame from the Pi camera as a NumPy array
    frame = picam2.capture_array()

    # Resize frame to increase speed
    small_frame = cv2.resize(frame, (0, 0), fx=0.5, fy=0.5)

    # Face detection and encoding
    face_locations = face_recognition.face_locations(small_frame) #use local photo data
    face_encodings = face_recognition.face_encodings(small_frame, face_locations) #use live photo data

    face_names = []

    for face_encoding in face_encodings:
        # Compare this face to our known faces
        matches = face_recognition.compare_faces(known_encodings, face_encoding, tolerance=0.6) #loop through and compare photo data between live and local data.
        name = "Unknown" 
                            
        if True in matches:
            first_match_index = matches.index(True)
            name = known_names[first_match_index]

        face_names.append(name)

    # Draw detection boxes
    for (top, right, bottom, left), name in zip(face_locations, face_names):
        # because we resized frame to 0.5, scale locations back up
        top *= 2
        right *= 2
        bottom *= 2
        left *= 2

        cv2.rectangle(frame, (left, top), (right, bottom), (0, 255, 0), 2)
        cv2.putText(
            frame, name, (left, top - 10),
            cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2
        )

    # ---- 5. Show the result ----
    cv2.imshow("Pi Camera Face Recognition", frame)

    if cv2.waitKey(1) & 0xFF == ord("q"):
        break

cv2.destroyAllWindows()
picam2.stop()
