# Marginbell

An Android academic organizer written in Flutter. Start as a guest to use the planner, timetable, study library and ID studio offline. The initial name was unspecified, so this project uses Marginbell, a double-bookmark launcher mark, indigo primary and teal accent. All illustrations are native vector shapes or Material icons.

## First run on Windows

1. Install Flutter **3.35.7** (Dart is included), Python 3, and Android Studio. Install Android SDK Platform 36, Android SDK command-line tools and a device image. Use JDK 17 for Gradle. Add Flutter's bin directory to PATH.
2. Extract the ZIP. Open the folder containing this README and pubspec.yaml in Android Studio or VS Code.
3. Start an Android emulator or connect an Android 6.0+ phone with USB debugging enabled. For Google sign-in, choose an emulator image with Google Play services.
4. Run these commands in that folder. Use `python3` instead of `py` on macOS/Linux.

```powershell
flutter doctor -v
flutter doctor --android-licenses
flutter precache --android
py tool/bootstrap.py
flutter pub get
flutter devices
flutter analyze --no-fatal-infos
flutter test
flutter run
```

The bootstrap copies Gradle's standard launcher files from a temporary Android project generated with your Flutter installation. It preserves Marginbell's Android project and Dart files. The first build needs internet to fetch dependencies. Guest onboarding and ordinary use work offline after installation. To create a sideloadable development APK, run `flutter build apk --debug`. Output is `build/app/outputs/flutter-apk/app-debug.apk`.

## Firebase setup for email and Google sign-in

1. Create a Firebase project and a Cloud Firestore database. Register an **Android** app with package ID **app.marginbell.organizer**.
2. Under Authentication → Sign-in method, enable Email/Password and Google. Select a Google support email.
3. After bootstrapping and running Flutter once, get your debug signing fingerprints with the following commands. On macOS/Linux use `./gradlew signingReport`.

```powershell
cd android
.\gradlew.bat signingReport
cd ..
```

4. Add SHA-1 and SHA-256 from the debug variant to the Firebase Android app. Download the refreshed **google-services.json** and put it at **android/app/google-services.json**. A Google OAuth web client entry in this file supplies the default server client ID. For a release build, register the actual release signing fingerprints too.
5. Deploy the supplied user-isolation rules before signing in. In the Firebase CLI, run the commands below and replace YOUR_PROJECT_ID. Alternatively publish the contents of firestore.rules in the Firebase console's Firestore Rules editor.

```sh
firebase login
firebase deploy --only firestore:rules --project YOUR_PROJECT_ID
flutter clean
flutter pub get
flutter run
```

The Android Gradle plugin processes your config only when the JSON file exists. Flutter initializes Firebase from those Android resources. Guest mode requires no Firebase credentials. Use a full rebuild after adding or changing the config. Never add a Firebase service-account key to the app.

Firebase setup reference: https://firebase.google.com/docs/flutter/setup  
Google provider setup: https://firebase.google.com/docs/auth/flutter/federated-auth  
Android offline cache: https://firebase.google.com/docs/firestore/manage-data/enable-offline

## Short project plan and file guide

| Stage | Deliverable | Source |
|---|---|---|
| 1 | Record relationships, time rules and offline ownership | docs/SCHEMA.md, lib/src/model.dart |
| 2 | SQLite guest workspace, Firebase auth, Firestore snapshots, onboarding and navigation | lib/src/store.dart, lib/src/app.dart |
| 3 | Courses, checklist tasks, recurring timetable, calendar | lib/src/planner.dart |
| 4 | Folders, formatted notes, links, images, PDFs and flashcard practice | lib/src/study.dart |
| 5 | ID templates and PNG export, theme, reminders, backups and Plus concept | lib/src/settings.dart, lib/src/backup.dart |
| 6 | Feature checks, Android build and device acceptance | test/planner_test.dart, docs/TESTING.md, .github/workflows/android.yml |

```text
marginbell/
  android/                   Android app, Kotlin entry point, Gradle, original vector assets
  lib/main.dart              entry point and imports
  lib/src/                   Dart source organized by feature (see table above)
  test/planner_test.dart      domain and Flutter widget tests
  tool/bootstrap.py          Gradle wrapper installer
  docs/SCHEMA.md             record fields, ownership and relationships
  docs/TESTING.md            acceptance checklist, verification status, future ideas
  firestore.rules            private Firestore paths
  firebase.json              Firestore deployment target
  pubspec.yaml               pinned direct dependencies
  .github/workflows/         analyze, test, build and retain debug APK
```

## Try one complete workflow

From Home → Courses, add **Event Driven Programming**, code **EDP**, room **Lab 2**. Open the course and add a Tuesday 07:00–09:00 class, then add a task due today with two steps. Check one step in Task detail and confirm 50% progress. Open Calendar to see the task and recurring class for that date. In Study, add a folder called **Swing events**, then make a card asking which listener handles a button click. Flip it to reveal **ActionListener** and mark it known.

## Behavior and limits

- Home, Tasks, Timetable, Study and Settings are the five main destinations. Calendar, Courses and ID studio are reachable from Home. Course detail groups study materials by folder.
- Timetable uses a seven-day agenda with a course-colored stripe on each class block. Recurring classes use local wall time. Task deadlines store absolute instants. Today and Upcoming can overlap for a task due later today.
- Notes use editable paragraph blocks with body, heading, bold, italic and bullet styles. Images and PDFs open inside the app. HTTP(S) links use the default browser and their destinations may require internet.
- Embedded files and student photos have a **600 KiB** limit per item. This lets files travel with records and backups without a second storage service. The complete record is limited to 890,000 UTF-8 bytes.
- The first account sign-in and account deletion need internet. Previously signed-in users can work with cached coursework. The Firestore Android SDK queues changes for reconnection. Concurrent edits to the same document use last-write-wins. Different tasks and materials are separate documents.
- Guest and account workspaces are separate. To transfer guest work, export a backup, enter the account and import it. Import merges by record ID after validating the complete file. Theme/accent can transfer, while notification and student-card sync preferences remain device choices. Backups are readable JSON, including any photo or card. Android automatic app backups are disabled.
- Android reminders use inexact alarms and can arrive later under power-saving policies. The app schedules offsets of 60 or 1,440 minutes for unfinished tasks. Completed, deleted and signed-out tasks have their reminders removed. No remote messaging service is required.
- Student ID sync is an explicit per-device opt-in. Disabling it requests deletion of the account's shared card while keeping a local copy on this device. Export creates a personal reference card PNG.
- The Plus screen is a subscription design preview. There are no charges, gates or payment SDKs. Family sharing is a future feature.
- A cloud restore accepts up to 490 records in one batch. A single cascading cloud deletion supports 499 records. Guest imports support files up to 50 MiB. A debug build is the intended first-run target.
# MaginBell
