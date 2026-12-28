# Set up Kuber Family for Android

Kuber uses Android’s native Google account chooser. Supabase exchanges the Google ID token for a session, and PostgreSQL stores shared transactions. Personal spending stays in the phone’s SQLite ledger. The invitation site handles links separately from sign-in.

## 1. Create the project and install the database functions

1. Open the [Supabase dashboard](https://supabase.com/dashboard) and choose **New project**. Choose a region near your users, set a database password and store it in your password manager.
2. In the project, open **SQL Editor → New query**. Paste the entire contents of [the Family migration](supabase/migrations/202612210001_family.sql) and click **Run**. If you installed the earlier version of this same migration, run the updated file once to replace the functions. It preserves the existing tables and entries.
3. Check that the Data API is enabled under **Integrations → Data API** and that `public` is exposed. Keep the `kuber_family` schema private. The client calls two functions in `public`. The migration grants the required permissions.
4. Run [the permission and sync checks](supabase/tests/family_permissions.sql) as a separate SQL Editor query in the test project. The script rolls back its sample users’ actions. A successful run completes without an assertion or permissions error.
5. Open **Connect** and copy the project URL and publishable key. Keep the database password, service credentials and Google client secret out of the app. [Supabase Flutter guide](https://supabase.com/docs/guides/getting-started/quickstarts/flutter) · [API keys](https://supabase.com/docs/guides/api/api-keys)

## 2. Set up the invitation site

For the updated Family design, the local Cloudflare Worker is [kuber-family-ui-worker.js](mobile/build/kuber-family-ui-worker.js). The [static site archive](mobile/build/kuber-family-ui-pages.zip) is for a static host. Use the one that matches the current deployment. Both preserve the existing Android association and use the public preview function for the invitation name. A plain copy of the HTML with blank preview settings uses a generic title. No database credentials or Google secrets belong in these files.

The updated [Family migration](supabase/migrations/202612210001_family.sql) adds the active member count to the invitation preview. Apply it to the connected project before checking the count. Until then, Kuber shows “Invite only” for an unknown count.

1. Deploy [family_web](family_web) to a static HTTPS host that supports `_redirects`, or configure equivalent rewrites for `/join/*` and `/auth/callback` to `index.html`. The address bar must retain the original path and query. Use the resulting domain everywhere below. The examples use `join.yourdomain.com`.
2. Serve an Android Digital Asset Links file at `https://join.yourdomain.com/.well-known/assetlinks.json`. Use application ID `com.kuberai.mobile.dev`, the association for handling URLs and the public signing certificate for the installed APK. Use a separate test host for debug signing. Verify that the file returns JSON over HTTPS directly. [Android association instructions](https://developer.android.com/training/app-links/configure-assetlinks)
3. Disable URL logging for the invitation and callback paths where your host allows it. These URLs contain single-use tokens. The page links to the official Kuber GitHub Releases page. After a fresh install, open the invitation again.

## 3. Connect Google sign-in

1. In the existing Kuber project, open [Google Auth Platform → Branding](https://console.cloud.google.com/auth/branding). Set **App name** to **Kuber**. Complete any requested [brand verification](https://developers.google.com/identity/protocols/oauth2/production-readiness/brand-verification) and publish the branding when approved. Check the test users under **Audience** while testing.
2. Under [Clients](https://console.cloud.google.com/auth/clients), keep the existing **Web application** client. Its client ID is the audience for the Google ID token. If setting up a new project, create the Web client and register the Google provider callback shown by Supabase.
3. In the same Google project, add an **Android** client for package `com.kuberai.mobile.dev` and the release signing certificate’s SHA-1 fingerprint. Register a separate Android client for a debug certificate if using debug builds. To find the matching signing certificate locally, run `.\gradlew.bat signingReport` from `mobile/android` and use the matching variant. Keep the output private. [Android plugin setup](https://pub.dev/packages/google_sign_in_android)
4. In Supabase **Authentication → Sign In / Providers → Google**, enable Google. Under **Client IDs**, keep the Web client ID first and append the Android IDs separated by commas. Keep the Web client secret in Supabase. Save the changes. [Supabase Google provider setup](https://supabase.com/docs/guides/auth/social-sign-in/auth-google)
5. Leave the existing browser callback settings in place for older installations. Native sign-in needs no browser redirect or invitation site changes.

## 4. Configure and build the app

Start in the `mobile` directory. Edit the existing local `.env.family.json`. On a fresh checkout, copy `family.example.json` to `.env.family.json` first. Git ignores the local file.

| Field | Value |
| --- | --- |
| `FAMILY_SUPABASE_URL` | Project URL from Connect, e.g. `https://PROJECT_REF.supabase.co` |
| `FAMILY_SUPABASE_KEY` | Client publishable key beginning with `sb_publishable_` |
| `FAMILY_INVITE_HOST` | Host alone, e.g. `join.yourdomain.com` |
| `FAMILY_GOOGLE_WEB_CLIENT_ID` | The Web application client ID ending in `.apps.googleusercontent.com` |

For an Android debug build using the test host, run

```powershell
flutter build apk --debug --dart-define-from-file=.env.family.json
```

For a signed ARM64 release candidate with the production host, use the project’s existing signing configuration and update feed

```powershell
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define-from-file=.env.family.json --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber/releases/latest/download/latest.json
```

For Android Studio, use `--dart-define-from-file=.env.family.json` in the Flutter run configuration’s additional arguments with `mobile` as the working directory. Gradle reads the same settings to configure App Links. A build without the file shows a setup message in Family and keeps Personal available.

## 5. Verify before publishing

- Use two devices and separate Google accounts. Create a family, invite the second account, confirm the family name and tap **Join family**. Check that a third account cannot reuse the link.
- Share a purchase offline, change ₹850 to ₹700, then reconnect. Confirm both devices show ₹700 once. Repeat with a new purchase, add a comment and uncheck sharing before reconnecting. The other device should receive neither record.
- Pay a shared bill, undo it and verify both totals. Confirm a second member can comment and cannot edit the creator’s transaction. Remove that member and verify access is lost after reconnecting.
- Open an invite and tap **Continue with Google**. Cancel the chooser, then retry and select an account. Confirm the invite stays visible until you tap **Join family**, and check that no browser sign-in tab opened. Sign out and verify that you can choose a different account.

## Current behavior

Family sync uses a complete household snapshot on refresh, resume and periodic retries while Kuber is running. A change already sent to the server can be visible until the withdrawal syncs. Offline revocation takes effect on the device after it reconnects. Shared history stays with the group when a member leaves. The former member keeps their personal entries. Other members cannot settle their outstanding bills.
