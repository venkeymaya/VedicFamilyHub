# Release Checklist — Vedic Family Hub

## What is already deployed & ready
- **Firestore Rules** (`firestore.rules`): family-scoped access for `members`, `daily`, and `wishes`.
- **Cloud Functions** (`asia-south1`, Node 22):
  - `resolveNakshatra` (DOB + time + place → Janma Nakshatra)
  - `searchPlaces` (Open-Meteo Geocoding — no Google Maps key required)
  - `joinFamily` (6-digit invite code)
  - `dailyStarCheck` (45-day schedule + advance group alerts: on the day, 1 day, 1 week, 1 month before)
  - `leaveFamily`, `deleteAccount` (required for Play Store / App Store account deletion compliance)
  - `onWishCreated` (push notification to the family group when someone posts a wish)
- **App label**: `Vedic Family Hub` (`app/android/app/src/main/AndroidManifest.xml`)
- **Privacy Policy**: `docs/PRIVACY_POLICY.md`

---

## Steps to Publish on Google Play (Android)

### 1. Host the Privacy Policy
- Update `your-email@example.com` in `docs/PRIVACY_POLICY.md` with your real support email.
- Host it on a public URL (e.g., GitHub Pages or Firebase Hosting) — Google Play requires a live Privacy Policy URL.

### 2. Generate a Release Upload Keystore (one-time)
Run in PowerShell:
```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkey -v -keystore C:\Users\Hp\upload-keystore.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Then create `c:\MyProjects\VedicFamilyHub\app\android\key.properties` (do **not** commit this file):
```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=upload
storeFile=C:\\Users\\Hp\\upload-keystore.jks
```

### 3. Register the Release SHA-1 in Firebase (for Google Sign-In)
```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore C:\Users\Hp\upload-keystore.jks -alias upload
```
Copy the **SHA1** fingerprint and add it to **Firebase Console → Project Settings → Your Android App → Add fingerprint** (also add the Google Play App Signing SHA-1 from Play Console once you upload your first bundle).

### 4. Build the Signed App Bundle (`.aab`)
```powershell
cd c:\MyProjects\VedicFamilyHub\app
$env:JAVA_TOOL_OPTIONS='-Djava.net.preferIPv4Stack=true'
flutter build appbundle --release
```
Output: `app/build/app/outputs/bundle/release/app-release.aab`

### 5. Upload to Google Play Console
1. Open [Google Play Console](https://play.google.com/console) → **Create app**.
2. Start with **Internal testing** (share a link with your family right away without waiting for full review).
3. Complete **App content** (Privacy policy URL, Data safety form, Target audience, Account deletion URL/in-app steps).
4. Upload `app-release.aab` and roll out!

---

## Steps for Apple App Store (iOS)
*(Requires a Mac with Xcode)*
1. Upload your APNs Auth Key (`.p8`) in **Firebase Console → Project Settings → Cloud Messaging → Apple app configuration**.
2. In Xcode (`ios/Runner.xcworkspace`), enable **Push Notifications** and **Background Modes → Remote notifications**.
3. Run `flutter build ipa --release` and upload via Xcode Organizer / Transporter to App Store Connect.
