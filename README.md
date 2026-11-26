# BYD Prep — Android app (Flutter)

Student app for BYD Prep (NEET UG mock tests). Same brand, copy and flows as the
website in `../byd-prep`. iOS can be built from the same code later.

**Status:** UI complete, running on sample data. No backend yet.

## Run on the phone (USB debugging)

```powershell
$env:Path = "C:\src\flutter\bin;$env:Path"
flutter devices          # the POCO should be listed
flutter run              # debug build with hot reload
```

`flutter build apk --release` builds an APK you can share. It is still signed with the debug key; set up a release keystore before uploading to Play.

## Screens

| Area | Screens |
| --- | --- |
| Sign-in | Login (Google first, then email), Sign up (name, email, mobile, NEET year, password), Forgot password, Complete profile (mobile after Google sign-in) |
| Home | Greeting, resume banner, streak, Question of the Day, Note of the Day, Quick Test subjects, stats, mocks, recent results, focus areas |
| Mock Tests | List with live/upcoming countdowns, instructions, **exam** (timer, sections, NTA palette, mark for review, clear, submit summary, back-press guard, app-switch tracking), result, solutions with filters, report an error |
| Quick Test | Subject quizzes (15 Q), BYD curated quizzes, history; instant check with explanation and summary |
| Practice | Chapters by subject with progress, chapter page, untimed practice |
| Analytics | Stats, score trend chart, accuracy by subject, weakest and strongest chapters |
| Profile | Edit name / NEET year, change password, terms, privacy, log out, delete account |

## Connecting the API later

All screens talk only to `lib/data/repository.dart` (`Repository`). Today
`MockRepository` (`lib/data/mock_repository.dart`) fills it with sample data.
When the domain and API are ready:

1. Add an `ApiRepository implements Repository` (HTTP + Better Auth session token).
2. Swap it in `lib/main.dart` (`AppState(MockRepository())`).
3. Point Terms / Privacy (`LegalScreen`) at the live website pages.

## Waiting on the client

- **Official logo:** replace the SVG in `lib/widgets/logo.dart`, then re-run
  `python tool/make_icons.py android/app/src/main/res` (or use `flutter_launcher_icons`) for `android/app/src/main/res/mipmap-*`
  and `branding/play_store_icon_512.png`.
- **Package name:** currently `com.bydeducation.byd_prep`. It can't be changed
  after the first Play Store upload, so confirm it (e.g. match the domain) before then.
- Google sign-in needs an OAuth client for Android (SHA-1 of the release key).
