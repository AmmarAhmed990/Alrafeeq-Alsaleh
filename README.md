# الرفيق الصالح — Android app (Flutter + Supabase)

"أحب الأعمال إلى الله أدومها وإن قلّ"

Group Quran-completion reminder. The host creates a group and a daily portion (for example 4 pages). Everyone reads, taps "I finished", and gets a check mark. Friends who have not finished can be nudged. The Quran can be read inside the app. No Firebase.

## 1. Supabase (once)

1. Dashboard -> SQL Editor -> New query -> paste `schema.sql` -> Run.
2. Authentication -> Sign In / Providers -> turn on **Anonymous Sign-Ins**.

The project URL and key are already in `lib/config.dart`.

## 2. Build the APK (Windows)

Install Flutter (flutter.dev) and Android Studio. Unzip this folder, open PowerShell inside it, and run:

```
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

The script creates the Flutter project next to this folder, copies the code, fixes the Android manifest and builds the APK at
`alrafeeq_alsaleh\build\app\outputs\flutter-apk\app-release.apk`.
Send the file on WhatsApp. Friends allow "install unknown apps" and install it.

To test on your phone first: `cd ..\alrafeeq_alsaleh` then `flutter run`.

## 3. The Quran text

The reader works in two ways:

- **From a file inside the app (offline).** Put your Quran file at `assets/quran/pages.json` in this folder before running `setup.ps1`, in this shape. The key is the mushaf page number 1 to 604:

```
{
  "1": [ { "surah": "سورة الفاتحة", "n": 1, "text": "..." }, ... ],
  "2": [ ... ],
  "604": [ ... ]
}
```

  Then set `localQuranCredit` in `lib/config.dart` to the source of your file, so it is shown under the text.
- **From the internet (default until you add the file).** Each page is downloaded from alquran.cloud the first time it is read, then kept on the phone.

If your file is in a different format, send it and it can be converted to the shape above.

## Not included

Phone push notifications. A nudge shows inside the app when a friend opens it.
