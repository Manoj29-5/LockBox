from flask import Flask
from flask import render_template
from flask import redirect
from flask import request
from flask import session
from flask import jsonify
from flask import url_for
from flask import flash 
from datetime import datetime, timezone, date, timedelta
from firebase_client import register_new_user, get_user_by_email, get_anomalies, get_accesslogs, get_booked_slots
from mqtt_client import publish_booking, disconnect_mqtt

app = Flask(__name__)
app.secret_key = 'lockbox-sysc3010-secret'


#Login page with email verifying

#index page
@app.route('/')
def index():
    return redirect(url_for('login'))


@app.route('/login', methods=['GET', 'POST'])
def login():
    #login page that verify email exists in Firebase
    if request.method == 'POST':
        email = request.form.get('email')
        password = request.form.get('password')
        
        # Check if user exists
        existing_user = get_user_by_email(email)
        
        #check user valid from firebase by email
        if existing_user == None:
            flash('Email not found. Please register first.', 'error')
            return redirect(url_for('login'))
            
        if existing_user.get('password', '') != password:
            flash('Invalid credentials. Please try again.', 'error')
            return redirect(url_for('login'))
        
        session['user'] = {
		    'name': existing_user['name'],
            'email': email,
            'user_id': existing_user['id'],
            'pin': existing_user['pin'],
            'password': password
        }
        flash('Welcome back', 'success')
        return redirect(url_for('bookingSlot'))
    
    return render_template('login.html')


@app.route('/register', methods=['GET','POST'])
#Register new user and sends data to Firebase
def register():
    if request.method == 'POST':
        name = request.form.get('name')
        email = request.form.get('email')
        password = request.form.get('password')
        confirm_password = request.form.get('confirm_password')
       
        
        if not all([name, email, password,confirm_password]):
            flash('All fields required', 'error')
            return redirect(url_for('register'))
            
        if password != confirm_password:
            flash('Passwords do not match. Please try again.', 'error')
            return redirect(url_for('register'))
        
        #Send to Firebase 
        result = register_new_user(name=name, email=email, password=password)
        #Store in session
        session['user'] = {
            'name': name,
            'email': email,
            'user_id': result['generated_user_id'],
            'pin': result['generated_pin'], 
            'password' : password
        }
        
        flash('Registration successful!', 'success')
        return redirect(url_for('bookingSlot'))
       
    return render_template('register.html')
   

@app.route('/logout')
#log out user 
def logout_route():
    session.clear()
    flash('have been logged out', 'info') 
    return redirect(url_for('login'))


@app.route('/bookingSlot', methods=['GET', 'POST'])
#"Booking slot page
def bookingSlot():
    if 'user' not in session:
        return redirect(url_for('login'))
        
    today = date.today().isoformat()
    max_date = (date.today() + timedelta(days=365*5)).isoformat()
    
    booked_slots = get_booked_slots(session['user']['user_id'])
    booked_keys = [
        b['starttime'][:10] + '|' + b['starttime'][11:16]
        for b in booked_slots
        if b.get('starttime') and len(b['starttime']) >= 16
    ]

    if request.method == 'POST':
        method = request.form.get('method')
        selected_slots = request.form.getlist('selected_slots')
        booking_date = request.form.get('booking_date')  
 
        if not method:
            flash('Please select an authentication method', 'error')
            return render_template('bookingSlot.html',user=session['user'], today=today, max_date=max_date,booked_keys=booked_keys)
        if not booking_date:
            flash('Please select an booking date', 'error')
            return render_template('bookingSlot.html',user=session['user'], today=today, max_date=max_date,booked_keys=booked_keys)          
        if not selected_slots:
            flash('Please select at least one time slot', 'error')
            return render_template('bookingSlot.html', user=session['user'], today=today, max_date=max_date,booked_keys=booked_keys)
            
        if method == "PIN":
            session['booking'] = {
                'method': method,
                'slots': selected_slots,
                'date': booking_date,
                'auth': session['user']['pin']
            }

        else:
            session['booking'] = {
                'method': method,
                'slots': selected_slots,
                'date': booking_date
            }

        return redirect(url_for('bookingSummary'))
 
    return render_template('bookingSlot.html',user=session['user'], today=today, max_date=max_date,booked_keys=booked_keys)
        


@app.route('/bookingSummary', methods=['GET', 'POST'])
def bookingSummary():
    #Booking summary page 
    if 'user' not in session:
        return redirect(url_for('login'))
 
    booking = session.get('booking', {})
    method = booking.get('method', '')
    selected_slots = booking.get('slots', [])
    auth = booking.get('auth', None)
    booking_date = booking.get('date', date.today().isoformat())
 
    slot_labels = {
        "9:00":  "9:00-9:30 AM",
        "9:30":  "9:30-10:00 AM",
        "10:00": "10:00-10:30 AM",
        "10:30": "10:30-11:00 AM",
        "11:00": "11:00-11:30 AM",
        "11:30": "11:30-12:00 AM",
        "12:00": "12:00-12:30 PM",
        "12:30": "12:30-1:00 PM",
        "13:00": "1:00-1:30 PM",
        "13:30": "1:30-2:00 PM",
        "14:00": "2:00-2:30 PM",
        "14:30": "2:30-3:00 PM",
        "15:00": "3:00-3:30 PM",
        "15:30": "3:30-4:00 PM",
        "16:00": "4:00-4:30 PM",
        "16:30": "4:30-5:00 PM",
        "17:00": "5:00-5:30 PM",
        "17:30": "5:30-6:00 PM",
    }
 
    slot_display = [slot_labels.get(s, s) for s in selected_slots]
 
    if request.method == 'POST':
        confirmed_slots = []
        all_success = True
 
        for slot in selected_slots:
            try:
                hour, minute = map(int, slot.split(':'))
                slot_date = date.fromisoformat(booking_date)
                slot_start = datetime(slot_date.year, slot_date.month, slot_date.day, hour, minute, 0, tzinfo=timezone.utc)
                slot_end = slot_start + timedelta(minutes=30)
                now = datetime.now(timezone.utc)
                
                if slot_end <= now:
                    print(f"BOOKING Skipped:slot {slot} on {booking_date} has already passed")
                    all_success = False
                    continue
					
                success = publish_booking(
                    user_id=session['user']['user_id'],
                    email=session['user']['email'],
                    name=session['user']['name'],
                    slot_start=slot_start,
                    slot_end=slot_end,
                    method=method, 
                    booking_date=booking_date
                )
 
                if success:
                    confirmed_slots.append(slot_labels.get(slot, slot))
                else:
                    all_success = False
 
            except Exception as e:
                print(f"BOOKING Error: {e}")
                all_success = False
 
        session.pop('booking', None)
 
        if confirmed_slots:
            flash(f'Booking confirmed for {len(confirmed_slots)} slot(s)!', 'success')
        if not all_success:
            flash('Some slots could not be booked', 'warning')
 
        return redirect(url_for('dashboard'))
 
    return render_template('bookingSummary.html',user=session['user'],method=method,slot_display=slot_display, auth=auth, booking_date=booking_date)

   
@app.route('/dashboard')
#dashboard
def dashboard():
    if 'user' not in session:
        return redirect(url_for('login'))
    
    anomalies = get_anomalies()
    access_logs = get_accesslogs()
    return render_template('dashboard.html', user=session['user'], anomalies=anomalies, access_logs=access_logs)


# @app.route('/anomalies')
# #Show anomaly reports page
# def show_anomalies():
    # if 'user' not in session:
        # return redirect(url_for('login'))
    
    # anomalies = get_anomalies()
    # return render_template('anomalies.html', user=session['user'], anomalies = anomalies)

# ========== API ROUTES (JSON) ==========
@app.route('/api/slots')
def api_get_slots():
    """API endpoint for JavaScript to fetch available slot data"""
    all_slots = [
        {"value": "9:00",  "display": "9:00 AM - 9:30 AM"},
        {"value": "9:30",  "display": "9:30 AM - 10:00 AM"},
        {"value": "10:00", "display": "10:00 AM - 10:30 AM"},
        {"value": "10:30", "display": "10:30 AM - 11:00 AM"},
        {"value": "11:00", "display": "11:00 AM - 11:30 AM"},
        {"value": "11:30", "display": "11:30 AM - 12:00 PM"},
        {"value": "12:00", "display": "12:00 PM - 12:30 PM"},
        {"value": "12:30", "display": "12:30 PM - 1:00 PM"},
        {"value": "13:00", "display": "1:00 PM - 1:30 PM"},
        {"value": "13:30", "display": "1:30 PM - 2:00 PM"},
        {"value": "14:00", "display": "2:00 PM - 2:30 PM"},
        {"value": "14:30", "display": "2:30 PM - 3:00 PM"},
        {"value": "15:00", "display": "3:00 PM - 3:30 PM"},
        {"value": "15:30", "display": "3:30 PM - 4:00 PM"},
        {"value": "16:00", "display": "4:00 PM - 4:30 PM"},
        {"value": "16:30", "display": "4:30 PM - 5:00 PM"},
        {"value": "17:00", "display": "5:00 PM - 5:30 PM"},
        {"value": "17:30", "display": "5:30 PM - 6:00 PM"},
    ]
    return jsonify({"slots": all_slots})
    
# @app.route('/api/anomalies')
# def api_get_anomalies():
    # #Return anomaly data for frontend display
    # return jsonify(get_anomalies()) 
    


# ========== CLEANUP ==========
@app.teardown_appcontext
def cleanup(error):
    disconnect_mqtt()

if __name__ == '__main__':
    app.run(debug=False, host='0.0.0.0', port=5000)
