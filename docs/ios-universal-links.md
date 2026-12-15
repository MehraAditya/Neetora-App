# Opening neetora.com links in the iOS app (Universal Links)

The Android app opens student pages of neetora.com through App Links (see the
intent filter in `android/app/src/main/AndroidManifest.xml`). The iOS app does
the same through Universal Links. `lib/router.dart` turns each web path into
its screen on both platforms, so nothing in Dart is iOS specific.

## In the app (this repo)

- `ios/Runner/Runner.entitlements` asks for the Associated Domain
  `applinks:neetora.com`. The Runner target points at it with
  `CODE_SIGN_ENTITLEMENTS` for Debug, Release and Profile.
- Flutter hands the link to go_router by itself (Flutter deep linking is on by
  default since 3.27, and `FlutterSceneDelegate` passes Universal Links on).

## In the Apple Developer account

- The App ID `com.neetora.app` needs the **Associated Domains** capability.
  With automatic signing, Xcode turns it on the first time it signs a build
  that has the entitlement. Otherwise tick it under Certificates, Identifiers &
  Profiles > Identifiers > com.neetora.app, then refresh the profiles.
- Note the **Team ID** (Membership details). The website file needs it.

## On the website (neetora-web)

Host [`docs/well-known/apple-app-site-association`](well-known/apple-app-site-association)
with `TEAM_ID` replaced by the 10 character Team ID, so that the app ID reads
like `ABCDE12345.com.neetora.app`.

- URL: `https://neetora.com/.well-known/apple-app-site-association`
  (no `.json` extension).
- Served over HTTPS with a valid certificate, status 200, and **no redirect**.
- `Content-Type: application/json`.
- Public: no log-in, cookie wall, bot check or geo block. Apple's CDN fetches
  the file, not the phone, so a firewall that blocks unknown clients breaks it.
- Under 128 KB (it is well under).
- Keep `/.well-known/assetlinks.json` for Android as it is; the two files sit
  side by side.

Next.js: put the file at `public/.well-known/apple-app-site-association` and
set the header in `next.config`, for example:

```js
async headers() {
  return [{
    source: '/.well-known/apple-app-site-association',
    headers: [{ key: 'Content-Type', value: 'application/json' }],
  }];
}
```

Check it with
`curl -i https://neetora.com/.well-known/apple-app-site-association` and with
Apple's CDN copy, which can lag by up to a day:
`curl -i https://app-site-association.cdn-apple.com/a/v1/neetora.com`.

## Paths

The same list as Android. `/admin` stays in the browser, and so does any path
not listed.

| Web path | Screen |
| --- | --- |
| `/`, `/dashboard` | Home |
| `/login`, `/signup` | Log in, sign up |
| `/quick-test` | Quick test |
| `/tests`, `/tests/<id>` | Mock tests, one test |
| `/results/<id>` | One result |
| `/practice`, `/analytics`, `/revision`, `/profile`, `/alerts` | Same names |
| `/privacy`, `/terms` | Legal pages |

When a path is added or removed, change it in three places: the Android intent
filter, the `apple-app-site-association` file (and the copy on the website),
and `lib/router.dart`.

Only `neetora.com` is listed, like on Android. If `www.neetora.com` should open
the app too, add `applinks:www.neetora.com` to the entitlements, a `www` host
to the Android filter, and host both files on `www` as well.

## Testing

Test on a real device with a signed build. Tap a link in Notes or Messages (typing
it in Safari's address bar does not open the app). For a development build,
`applinks:neetora.com?mode=developer` plus Settings > Developer > Associated
Domains Development skips Apple's CDN.
