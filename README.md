# Vedic Family Hub

Flutter + Firebase app for Nakshatra (star) birthdays, family tree, Panchang & Sankalpam.

```
app/         Flutter client (Android + iOS)
functions/   Cloud Functions (TypeScript)
firestore.rules
```

## Phase 1 status
- ✅ Google sign-in, create family / join with 6-digit code
- ✅ Add member: **Manual** (month + star) or **Automatic** (DOB + time + city → Free Astrology API)
- ✅ Family calendar: Tamil Solar (default) or Amanta Lunar
- ✅ `dailyStarCheck`: after local sunrise, computes the star **prevailing for most of the day**
  (Moon longitude at sunrise vs next sunrise) and pushes FCM alerts to all family devices
- ✅ Firestore security rules (family-scoped)

## One-time setup (Windows)
1. Install **Flutter SDK** (https://docs.flutter.dev/get-started/install/windows) and **Node.js 20**.
2. `npm i -g firebase-tools` then `dart pub global activate flutterfire_cli`
3. Create a Firebase project (Blaze plan), enable **Auth → Google**, **Firestore**, **Cloud Messaging**.
4. Generate platform folders & config:
   ```powershell
   cd app
   flutter create . --org com.vedicfamilyhub --platforms android,ios
   flutter pub get
   flutterfire configure   # overwrites lib/firebase_options.dart
   ```
5. Secrets for functions:
   ```powershell
   firebase use <project-id>
   firebase functions:secrets:set ASTRO_API_KEY        # freeastrologyapi.com key
   firebase functions:secrets:set GOOGLE_MAPS_API_KEY  # Places API (New) + Time Zone API enabled
   ```
6. Deploy: `cd functions; npm i; npm test; cd ..; firebase deploy --only functions,firestore`
7. Run app: `cd app; flutter run`

### Push notifications
Android uses FCM's default channel. iOS needs an APNs key uploaded in Firebase Console → Cloud Messaging,
plus the Push Notifications & Background Modes (remote notifications) capabilities in Xcode.
