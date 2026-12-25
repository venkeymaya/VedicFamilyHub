# Progress Log

## Session 1 — 2026-11-07/08

### Done
- Phase 1 code written: Flutter app (`app/`) + Cloud Functions (`functions/`) + `firestore.rules`.
- Installed: Flutter 3.47.9 (`C:\src\flutter`), Git, Node 26, Android Studio 2026.2, Android cmdline-tools.
- `ANDROID_HOME` = `%LOCALAPPDATA%\Android\Sdk`.
- `flutter doctor`: no issues. `flutter analyze`: no issues. `flutter test`: pass.
- Backend: `npm.cmd run build` OK, 12/12 Jest tests pass (fixed float bug in most-of-day rule).
- Gradle 9.3.1 downloaded (needed IPv4 workaround).

## Session 2 — 2026-11-10
- ✅ NDK 28.2.13676358 installed manually; Android platforms 34/35/36 + CMake auto-installed.
- ✅ `flutter build apk --debug` succeeded → `app/build/app/outputs/flutter-apk/app-debug.apk`
  (network DNS for dl.google.com was flaky; a retry worked).

## Session 3 — 2026-11-13/14
- ✅ `firebase use vedicfamilyhub` and `flutterfire configure` succeeded.
- ✅ `firestore.rules` deployed.
- ✅ Replaced Google Places/Timezone with Open-Meteo Geocoding (no Google Maps key needed).
- ✅ Deployed all 4 Cloud Functions (`resolveNakshatra`, `searchPlaces`, `joinFamily`, `dailyStarCheck`) on Node 22 (`asia-south1`).
- ✅ Registered debug SHA-1 fingerprint on Firebase, updated `google-services.json`, built `app-debug.apk`, and launched the app on the `Pixel_10_Pro_XL` emulator.

### Gotchas
- PowerShell blocks `npm.ps1` → use `npm.cmd`.
- Java network downloads time out over IPv6 → set `JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true`.
- winget msstore source fails → add `--source winget`.

## Session 4 — 2026-11-17 (Phase 1+2 Complete & Release-Ready)
- ✅ **45-Day Nakshatra Calendar & 30-Day Upcoming Birthdays**: client + server ephemeris (`generateSchedule`), Tamil Nadu city quick-select, and configurable group wish alerts (`on the day`, `1 day before`, `1 week before`, `1 month before`).
- ✅ **Multi-Family Switching**: join/create multiple families, switch active family from the Home app bar.
- ✅ **Phase 2 — Family Tree**: `parentId`/`spouseId` pickers in `AddMemberScreen`, interactive pan/zoom `FamilyTreeScreen`, cycle-safe `buildTree` unit tested.
- ✅ **Phase 2 — Wish Board**: real-time family feed (`WishBoardScreen`), quick blessings, and `onWishCreated` group push notifications.
- ✅ **Release & Compliance**: `leaveFamily`, `deleteAccount`, `docs/PRIVACY_POLICY.md`, app label `Vedic Family Hub`, release `key.properties` signing support, `RELEASE_CHECKLIST.md`.
- ✅ **Verified & Deployed**:
  - 13/13 backend Jest tests pass; all 7 Cloud Functions (`resolveNakshatra`, `searchPlaces`, `joinFamily`, `dailyStarCheck`, `leaveFamily`, `deleteAccount`, `onWishCreated`) and `firestore.rules` deployed to `vedicfamilyhub` (`asia-south1`, Node 22).
  - `flutter analyze` (0 issues), 4/4 Flutter tests pass, and `flutter build appbundle --release` built `app/build/app/outputs/bundle/release/app-release.aab` (54.0 MB).
