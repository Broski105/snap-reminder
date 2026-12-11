# Snap Reminder

Camera-first memo app: snap a photo, speak or type a note, and get reminded at the right time. Offline-first, no duplicates, with a daily quote or security tip.

**Flutter + Firebase · Android APK and iPhone web app · French and English**

## Features

- **Camera first**: the app opens on the camera. Take a photo, then dictate or type one line.
- **Understands dates in French and English**: "examen le 17 février à 10h", "relire ce livre dans 3 jours", "call mom in 20 minutes", "boire de l'eau toutes les 2 heures".
- **Reminders** at the due time and/or 10 min, 30 min, 1 h or 24 h before; repeats every N minutes, every N hours, daily, weekly or monthly.
- **No duplicates**: the same subject at the same date and minute is refused ("Exam 17 Feb 10:00" twice). The same subject at another time is fine. The check is per user.
- **Urgent / Later / Done** lists: urgent = flagged by hand or due within 48 hours. Done memos are kept 30 days.
- **Quote of the day**: 8 packs built into the app (motivation, wisdom, faith, digital security, general knowledge, science, productivity, well-being). With an account, more packs download from this repo's GitHub Pages.
- **Works offline**. An optional Google account backs up memos and restores them on a new phone.
- **Android extras**: Quick Settings tile ("Snap") that opens the camera, and a home screen widget.
- **iPhone (web app)**: after saving a memo, "Add to Calendar" creates a Calendar event with alarms, so the iPhone rings even offline.

## Download

- **Android**: <https://broski105.github.io/snap-reminder/> → *Download the app (APK)*
- **iPhone**: same page → *Open the web app* in Safari → Share → *Add to Home Screen*

## Run it yourself

1. Install Flutter 3.27 and Java 17.
2. Clone the repo, then add the platform files once:
   ```sh
   flutter create --platforms=android,web --org com.broski105 --project-name snap_reminder .
   ```
3. Copy `.env.example` to `.env` and fill it in (leave it empty to run offline-only).
4. Run:
   ```sh
   flutter run --dart-define-from-file=.env
   ```

## Firebase setup (optional, for sign-in and backup)

1. Create a project in the [Firebase console](https://console.firebase.google.com/) (free Spark plan).
2. **Authentication** → Sign-in method → enable **Google**.
3. **Firestore Database** → create it, then paste the rules from `firebase/firestore.rules`.
4. Project settings → add an **Android app** (`com.broski105.snapreminder`) with the SHA-1 of your signing key, and a **Web app**.
5. Put the values in `.env` locally, and as **repository secrets** for the build (Settings → Secrets and variables → Actions):
   `FIREBASE_API_KEY_ANDROID`, `FIREBASE_API_KEY_WEB`, `FIREBASE_PROJECT_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_APP_ID_ANDROID`, `FIREBASE_APP_ID_WEB`, `GOOGLE_WEB_CLIENT_ID`.
6. Authentication → Settings → Authorized domains → add `broski105.github.io`.

Photos are shrunk to a small JPEG and stored inside the memo in Firestore, so no paid Storage bucket is needed.

## Build and publish

Every push to `main` runs GitHub Actions: tests, the Android APK, the web app, and the GitHub Pages site (download page, web app, online quote packs). A tag such as `v1.0.0` also attaches the APK to a GitHub Release.

In the repo settings, set **Pages → Source** to **GitHub Actions**.

To sign the APK with your own key (recommended, and required to keep updating the same app), add these secrets: `KEYSTORE_BASE64` (`base64 -w0 upload.jks`), `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`. Keep a backup of the keystore: if you lose it, you can't publish updates.

## Security

- `.env`, `android/key.properties`, keystores and Firebase config files are listed in `.gitignore` and never committed. `.env.example` shows the key names only.
- Firebase client keys end up inside any app that uses them, so they are not secrets. The data is protected by **Firestore rules** (each user reaches only `users/{uid}/memos`) and should also be protected by **App Check** and **API key restrictions** (Android package + SHA-1, and the GitHub Pages domain) in Google Cloud.
- Real secrets (signing key) live only in GitHub encrypted secrets and on your computer.
- Turn on **secret scanning** and **push protection** in the repo settings.

## Adding quote packs

- Built-in (offline): `assets/packs/<id>.json`, listed in `lib/services/quotes.dart`.
- Online: add `packs_online/<id>.json` and list it in `packs_online/catalog.json`.

Format:
```json
{ "id": "cooking", "fr": "Cuisine", "en": "Cooking", "version": 1,
  "entries": [ { "fr": "…", "en": "…" } ] }
```

Bible verses use the Louis Segond 1910 (French) and King James (English) translations, both in the public domain.

## Project layout

```
lib/
  models/memo.dart            memo, repeat rules
  services/parser.dart        dates and times in French and English
  services/duplicates.dart    duplicate check
  services/reminder_plan.dart which notifications to schedule
  services/notifications_*.dart  Android scheduling / web stub
  services/account.dart       Google sign-in, Firestore backup
  services/quotes.dart        quote packs
  services/storage.dart       local database (Hive)
  state/app_state.dart        app logic
  ui/                         screens
android/                      tile, widget, manifest, Gradle
site/                         download page and privacy page
packs_online/                 packs served by GitHub Pages
firebase/firestore.rules      database security rules
```
