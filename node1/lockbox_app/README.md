# Lockbox    Flutter App

**Course:** SYSC 3010  
**Project Title:** Lockbox Access Control System  
**Node 1:** Flutter Mobile App
**Name:** Manoj Kuppuswamy Thyagarajan
**Student Number:** 101166589


## Project Summary

The Lockbox Flutter app is the mobile interface for the Lockbox Access Control System. It allows registered users to log in, book property viewing time slots, and receive a QR code by email that unlocks the physical lockbox during their booked window. The app connects directly to Firebase Realtime Database and Firebase Auth displaying the user's upcoming bookings, live lockbox status, and a full access log. It also sends a push notification 30 minutes before each booked slot and alerts the user in real time when a failed access attempt is detected at the lockbox.



## Repository Structure

```
lockbox_app/
├── android/                       # Android platform code
├── ios/                           # iOS platform code
├── linux/                         # Linux desktop platform code
├── macos/                         # macOS desktop platform code
├── windows/                       # Windows desktop platform code
├── web/                           # Web platform code
├── test/                          # Unit and widget tests
├── lib/
│   ├── main.dart                  # App entry point, Firebase init, theme setup
│   ├── theme.dart                 # App wide colors and email sanitizer utility
│   ├── ui_helpers.dart            # Reusable widgets and animations
│   ├── notification_service.dart  # Local push notification scheduling
│   └── screens/
│       ├── login_screen.dart      # Firebase Auth login screen
│       ├── register_screen.dart   # New user registration screen
│       ├── home_screen.dart       # Main dashboard with bottom nav
│       ├── booking_create_screen.dart  # Time slot picker and booking flow
│       ├── bookings_screen.dart   # All bookings list with QR access
│       ├── qr_screen.dart         # Full screen QR code display
│       └── access_log_screen.dart # Live access log from Firebase
├── .firebaserc                    # Firebase project alias config
├── .flutter plugins dependencies  # Auto generated plugin list
├── .gitignore
├── .metadata                      # Flutter project metadata
├── analysis_options.yaml          # Dart linting rules
├── firebase.json                  # Firebase hosting/deploy config
├── lockbox_app.iml                # IntelliJ module file
├── pubspec.lock                   # Locked dependency versions
├── pubspec.yaml                   # Flutter dependencies
└── README.md
```

**`main.dart`**
Entry point of the app. Initializes Firebase with the project credentials, sets the system UI overlay style (dark status bar), and launches the app starting at the login screen. Uses `MaterialApp` with a dark theme built from the custom `AppColors` palette.

**`theme.dart`**
Defines the full `AppColors` color palette used across every screen    background, surface, border, text, and status colors. Also contains `sanitizeEmail()`, a utility that converts an email address into a Firebase safe key by replacing `.` with `,` and `@` with `_at_`.

**`ui_helpers.dart`**
A collection of reusable UI components and animations used throughout the app. Includes `ShimmerBox` and skeleton loading cards (`BookingCardSkeleton`, `NextBookingSkeleton`) for loading states, `FadeSlideRoute` for smooth page transitions, and `PulsingDot` for animated live status indicators.

**`notification_service.dart`**
Handles local push notifications using `flutter_local_notifications`. Schedules a reminder 30 minutes before each booked viewing slot, supports cancelling individual or all reminders, and generates a stable notification ID from a booking's start time. Initializes timezone data on first use.

**`login_screen.dart`**
Handles user login via Firebase Auth (`signInWithEmailAndPassword`). Shows animated entry transitions, inline error messages for failed login attempts, password visibility toggle, and navigates to the home screen on success. Links to the registration screen for new users.

**`register_screen.dart`**
Handles new user registration via Firebase Auth (`createUserWithEmailAndPassword`). Validates all fields, checks password confirmation and minimum length, writes the user's name and email to Firebase Realtime Database under `users/{uid}`, and navigates directly to the home screen on success.

**`home_screen.dart`**
The main screen after login. Contains a bottom navigation bar with three tabs: Home, Bookings, and Access Log. The Home tab shows the user's next upcoming booking, lockbox live status, a viewing checklist, and a "How It Works" guide. Watches Firebase for new failed access attempts in real time and shows a snackbar alert with a link to the access log.

**`booking_create_screen.dart`**
Allows users to pick a date and one or more 30 minute time slots (9 AM – 11:30 PM) for a property viewing. Checks Firebase for already taken slots, lets the user choose a failsafe method (RFID or PIN), and writes a `pending_bookings` entry to Firebase to trigger QR generation on Node 1. Also schedules a local push notification reminder 30 minutes before the slot.

**`bookings_screen.dart`**
Displays all of the current user's bookings fetched from Firebase `qrcodes/`. Tabs filter by All, Active, and Past. Active bookings can be tapped to view the QR code. Expired and used bookings are marked accordingly. Supports swipe to delete to cancel an active booking, which removes it from Firebase and cancels its notification.

**`qr_screen.dart`**
Full screen QR code display for an active booking. Shows the QR image fetched or generated from the booking's codehash, along with the time slot details and failsafe method. Used when the user needs to present the QR code at the lockbox.

**`access_log_screen.dart`**
Displays a live updating list of all access events pulled from Firebase `accesslog/`. Shows each entry's method (QR, RFID, PIN), granted/denied status, timestamp, and user ID. Summary cards at the top show total, granted, and denied counts. Uses skeleton loading while data is fetched.



## Installation Instructions

### Requirements

  [Flutter SDK](https://docs.flutter.dev/get started/install) (3.x or later)
  Android Studio or VS Code with the Flutter extension
  Android device or emulator (API 21+)
  A Firebase project with Realtime Database and Authentication enabled (same project as Node 1)

### 1. Install Flutter

Follow the official guide for your OS:  
https://docs.flutter.dev/get started/install

Verify installation:

```bash
flutter doctor
```

All checkmarks should be green before continuing.

### 2. Clone the repo and navigate to the app

```bash
cd LockBox/Node\ 1/lockbox_app
```

### 3. Install dependencies

```bash
flutter pub get
```

### 4. Configure Firebase

The app is already configured with the project's Firebase credentials in `main.dart`. If you need to connect to a different Firebase project, update the `FirebaseOptions` in `main.dart`:

```dart
await Firebase.initializeApp(
  options: const FirebaseOptions(
    apiKey: "YOUR_API_KEY",
    appId: "YOUR_APP_ID",
    messagingSenderId: "YOUR_SENDER_ID",
    projectId: "YOUR_PROJECT_ID",
    databaseURL: "YOUR_DATABASE_URL",
  ),
);
```

### 5. Enable Firebase Authentication

In the Firebase Console, go to **Authentication → Sign in method** and enable **Email/Password**.

### 6. Set Firebase Realtime Database rules

In the Firebase Console, go to **Realtime Database → Rules** and set:

```json
{
  "rules": {
    ".read": "auth != null",
    ".write": "auth != null"
  }
}
```

   

## How to Run

### Run on a connected Android device or emulator

```bash
flutter run
```

### Build a release APK

```bash
flutter build apk   release
```

The APK will be at `build/app/outputs/flutter apk/app release.apk`.

   

## Verifying the Installation

When the app launches correctly you should see:

  The **Lockbox login screen** with the lock icon and gradient button
  You can **register a new account** and be taken directly to the home dashboard
  The **Home tab** loads your name, next booking (if any), and lockbox status from Firebase
  The **Bookings tab** shows your QR codes filtered by Active / Past
  The **Access Log tab** shows live entries from Firebase with granted/denied status

To verify Firebase is connected, register a new user    you should see the account appear in your Firebase Console under **Authentication → Users** and a new entry under **Realtime Database → users/**.

To verify notifications work, create a booking less than 30 minutes away a local notification should fire at the 30 minute mark.