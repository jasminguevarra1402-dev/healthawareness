# Firebase Setup & Offline Sync (Flutter)

This project now uses Firebase Auth + Firestore for auth and user data. Follow these steps to configure Firebase and run the app locally.

## 1) Add the Firebase packages
We already added these to `pubspec.yaml`:
- `firebase_core`
- `firebase_auth`
- `cloud_firestore`

Run:

```bash
flutter pub get
```

## 2) Create a Firebase project
1. Go to https://console.firebase.google.com/ and create a project.
2. Add an Android app and/or iOS app (and web if needed).

### Android
- Register package name (match `applicationId` in `android/app/build.gradle.kts`).
- Download `google-services.json` and place it in `android/app/`.
- Add the Google Services Gradle plugin as described in Firebase docs if not present.
- Add required `minSdkVersion` (Firebase requires min 19+ typically).
- Add SHA-1 (for Google sign-in if used).

### iOS
- Register bundle id and download `GoogleService-Info.plist`.
- Add it to `ios/Runner/` in Xcode.

## 3) Enable Authentication providers
In the Firebase Console > Authentication > Sign-in method enable `Email/Password`. Configure any additional providers if desired.

## 4) Firestore rules and offline persistence
- Firestore offline persistence is enabled by default on mobile. If you want to ensure it explicitly, set:

```dart
FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
```

- Configure Firestore rules in the Console to allow authenticated users to read/write their own documents.

Example rule (basic):

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

## 5) Project wiring
- We initialized Firebase in `lib/main.dart` with `Firebase.initializeApp()`.
- `lib/controllers/auth_controller.dart` now uses `firebase_auth` and `cloud_firestore`.
- `lib/views/login_page.dart` and `lib/views/signup_page.dart` call the controller for login/signup.

## 6) Local testing commands
```bash
flutter pub get
flutter analyze
flutter run
```

If you want to build an Android APK:

```bash
flutter build apk --release
```

## 7) Notes & alternatives (offline-first sync)
- Firestore provides built-in offline persistence + automatic sync when online — generally the easiest option for Flutter apps.
- Alternatives if you need stronger conflict resolution or advanced sync:
  - Couchbase Mobile + Sync Gateway — full offline-first sync.
  - MongoDB Realm — offline sync option (mobile SDKs).
  - Custom approach: local DB (Hive, Isar, SQLite) + server sync logic (more work).
  - Supabase / Appwrite — good backends but they don’t provide automatic offline sync out-of-the-box.

## 8) Next steps I can help with
- Add `google-services.json` / `GoogleService-Info.plist` wiring and platform Gradle edits.
- Run `flutter run` here and report runtime errors.
- Add unit / integration tests for auth flows.

---
If you'd like, I can now attempt to run the app (`flutter run`) and report any runtime build errors, or walk you through adding the Firebase platform files. Which do you prefer?