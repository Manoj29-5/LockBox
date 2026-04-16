# Node 2 for lockbox system 

**Course:** SYSC 3010  
**Project Name:** Lockbox access key control system  
**Node 2:** Frontend development 
**Name:** Wenxuan Han 
**Student Number:** 101256669 


## A summary of project 
Node 2 is a Flask-based web application serving as the frontend development for the Smart Lockbox system, handling user registration, authentication, booking management, and access log monitoring. Users can register with their name, email, and password, where a unique User ID and 4-digit PIN are automatically generated and stored in Firebase Realtime Database, while login verifies credentials by querying Firebase by email. Authenticated users can book lockbox access slots through a visual time slot picker, selecting an authentication method (RFID or PIN), a booking date up to 5 years ahead, and one or more 30-minute time slots between 9:00 AM and 6:00 PM. A booking summary page displays full details before confirmation, after which the booking is published to Node 1 via MQTT on the topic lockbox/booking/new. The dashboard displays a live access log fetched from Firebase, showing each access attempt's user ID, timestamp, method, and whether access was granted or denied, with all user data and access logs stored and retrieved from Firebase Realtime Database.  

---

## A description of repo(Repository Structure)

```
LockBox/
├── node2/                          # Flask web frontend
│   ├── templates/
│   │   ├── login.html              # Login page
│   │   ├── register.html           # Registration page
│   │   ├── bookingSlot.html        # Time slot page
│   │   ├── bookingSummary.html     # Booking confirmation page 
│   │   └── dashboard.html          # living access logging dashboard page 
│   ├── app.py                      # Flask routes and logic
│   ├── firebase_client.py          # Firebase REST API calls
│   ├── mqtt_client.py              # MQTT booking publisher
│   ├── test_firebase_client.py     # Firebase unit tests
│   ├── test_flask.py               # Flask route tests
│   ├── test_mqtt.py                # MQTT unit tests
│   ├── test_simple.py              # Basic tests
│   ├── README.md                   # README.md
│   └── .gitignore
```

**`app.py`**
Flask application that defines all routes, handles user sessions, and connects the frontend to Firebase and MQTT.

**`firebase_client.py`**
Handles all Firebase realtime database operations including user registration, login lookup, access log fetching, and booked slot retrieval.

**`mqtt_client.py`**
Connects to the Node 1 MQTT broker and publishes booking payloads when a user confirms a time slot after successfully booking time slots. 

**`templates/login.html`**
Login form that takes email and password and authenticates against Firebase.

**`templates/register.html`**
Registration form that creates a new user with an auto-generated ID and PIN in Firebase.

**`templates/bookingSlot.html`**
Time slot picker where users select a date, authentication method, and one or more 30-minute slots. In this case, each user can select multiple time slots at a same time. Before user select the mutiple time slots, they have to select one of authentication method (RFID or PIN) 

**`templates/bookingSummary.html`**
Summary page showing booking details before the user confirms and publishes via MQTT. The booking summary page will display unique user ID, summary of selected booking slots, method of authentication, booking date. 

**`templates/dashboard.html`**
Displays the live access log fetched from Firebase showing all lockbox access attempts.

---

## Installation Instructions

### web frontend development 

> Runs on **Raspberry Pi** 

#### 1. Update the system

```bash 
sudo apt update 
```

#### 2. go to current repository

```bash
cd LockBox/node2
```

#### 3. Create and activate a virtual environment

```bash
python3 -m venv venv
source venv/bin/activate
```

#### 4. Install dependencies

```bash
pip install flask
pip install paho-mqtt
pip install requests
pip install firebase-admin
```

#### 5. Configure Firebase

> Go to Firebase Console → Realtime Database → Rules
> make sure that .indexOn: ["email"] is set under users


#### 6. Configure MQTT broker IP

> connect the ip address from backend hostname 
> check with your backend system and open the terminal, do this below: 
```bash
hostname
```
>Update MQTT_BROKER to match backend's IP address
```bash
MQTT_BROKER = "backend.ip.address"
```
---


## How to run your system?

#### running the app.py 

```bash
cd LockBox/node2
python3 app.py
```


## How we will know that their installation is working correctly?
#### sample output when running python3 app.py(I only connect to local host in this case)  

```bash
(venv) austinhan07@WenxuanPi:~/Desktop/node2 $ python3 app.py
[MQTT] Broker unavailable, running without MQTT: timed out
 * Serving Flask app 'app'
 * Debug mode: off
WARNING: This is a development server. Do not use it in a production deployment. Use a production WSGI server instead.
 * Running on all addresses (0.0.0.0)
 * Running on http://127.0.0.1:5000
 * Running on http://172.17.165.203:5000
Press CTRL+C to quit
```
>>now you can open the frontend Web GUI via opening URL above from http://127.0.0.1:5000 
