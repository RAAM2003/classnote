# ClassNote

ClassNote is a local-first Flutter attendance app for LKG and UKG class teachers. Each teacher account starts with an empty roster and manages one classroom, such as “UKG Section A.” Teachers can mark children present or absent, record arrival and parent pickup times, and save one whole-class report for a date. Reports can be reviewed or downloaded as a readable PDF by day, week, month, or a custom date range. CSV remains available for spreadsheets, including a password-protected export.

## Privacy and account

- Sign-up asks for the teacher’s name and password; it does not add sample classrooms or students. Sign-in unlocks that teacher’s local ClassNote vault.
- The vault is an AES-GCM encrypted file. A key is derived from the account password with PBKDF2; the password and key are not saved.
- Attendance edits remain pending in memory until the teacher taps **Save whole-class report**. That action saves all children and their arrival, absence, and pickup details together for the selected date. Each saved day is also written as one encrypted report file; the roster, reports, and viewing history are kept in the encrypted vault. Locking the app clears the in-memory unlocked data.
- Exported backups are encrypted `.classnote` files. Protected CSV exports are encrypted `.csv.enc` files and can be decrypted in ClassNote with the account password. Plain CSV exports can be opened by spreadsheet apps and should be handled carefully.
- Attendance, student details, and viewing history are encrypted together in the vault. On Android/iOS, that encrypted vault is a file under the app's documents directory. Browsers do not expose app-private files in the same way, so web stores the encrypted vault in origin-scoped browser storage.
- There is no password reset service or server copy. Keep your password and an encrypted backup safe; losing the password means losing access to the vault.

## Build

The Android, iOS, and web runner projects are included. With Flutter installed, run from this directory:

```sh
flutter pub get
flutter run -d chrome
```

Android release artifacts:

```sh
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk build/app/outputs/flutter-apk/classnote.apk
flutter build appbundle --release
cp build/app/outputs/bundle/release/app-release.aab build/app/outputs/bundle/release/classnote.aab
```

iOS requires macOS with Xcode and Apple signing configuration:

```sh
flutter build ipa --release
```

The Android application ID and iOS bundle ID are `com.raam.classnote`. Set your Apple Developer team and signing profile in Xcode before creating a signed IPA. If that bundle ID is unavailable to your Apple team, choose another unique ID in Xcode and keep it consistent across the Runner configurations.

The custom ClassNote launcher icon is sourced from `assets/branding/classnote-icon.svg`. On macOS, regenerate the Android, iOS, and web raster icon sizes with:

```sh
swift tools/generate_classnote_icons.swift
```
