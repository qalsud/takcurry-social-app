# takCurry

A social Flutter app for discovering, hosting, and joining local curry events. Built as a 3-day MVP with Firebase backend, Google Maps integration, and Razorpay payments.

## Features

- Email/password and Google Sign-In authentication
- Host curry events with location, time, and category
- Discover nearby events on a map
- Event detail view with chat
- Profile management
- Payments via Razorpay
- Firebase Analytics and Crashlytics

## Tech Stack

- **Framework:** Flutter (Dart SDK >= 3.0.0)
- **Backend:** Firebase (Auth, Firestore, Storage, Analytics, Crashlytics)
- **Maps & Location:** google_maps_flutter, geolocator, geoflutterfire_plus, geocoding
- **Auth Providers:** Firebase Auth, Google Sign-In
- **Payments:** razorpay_flutter
- **State / Streams:** rxdart
- **Media:** image_picker, cached_network_image, flutter_image_compress
- **i18n / formatting:** intl

## Prerequisites

- Flutter SDK (>= 3.0.0) — https://docs.flutter.dev/get-started/install
- Dart SDK (bundled with Flutter)
- Android Studio (for Android builds) and/or Xcode (for iOS builds)
- Firebase CLI — https://firebase.google.com/docs/cli
- A Firebase project (the included `firebase.json` is wired to `takcurryapp-f18c4`)

## Setup

```bash
# 1. Install dependencies
flutter pub get

# 2. (Optional) Reconfigure Firebase for your own project
#    Requires FlutterFire CLI: https://firebase.flutter.dev/docs/cli
flutterfire configure

# 3. Run the app
flutter run                 # connected device
flutter run -d <deviceId>   # specific device
```

## Project Structure

```
lib/
  main.dart                  # App entry point
  firebase_options.dart      # Firebase configuration
  models/                    # Data models (event, category)
  screens/                   # UI screens
    auth/                    # Login / Signup
    chat/                    # Chat list and conversation
    event/                   # Host, detail, location picker
    events/                  # My events
    home/                    # Home tab and map
    profile/                 # Profile
  services/                  # Business logic (auth, db, payments, etc.)
assets/                      # Static assets (icons, images)
android/ ios/ web/ macos/ linux/ windows/  # Platform projects
firebase.json                # Firebase project configuration
firestore.rules              # Firestore security rules
storage.rules                # Cloud Storage security rules
```

## Firebase

- The repository ships with the Firebase config for project `takcurryapp-f18c4`.
- If you fork this project, replace `android/app/google-services.json` and `lib/firebase_options.dart` with your own.
- Update `firebase.json` so `flutter > platforms > android > default > projectId` matches your project.
- Security rules are committed (`firestore.rules`, `storage.rules`) — review and tighten before production use.

## Building

```bash
# Android
flutter build apk
flutter build appbundle

# iOS
flutter build ios

# Web / desktop
flutter build web
flutter build macos
flutter build linux
flutter build windows
```

## License

TBD — add a `LICENSE` file before going public if you intend to open-source this project.
