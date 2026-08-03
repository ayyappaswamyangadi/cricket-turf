# Firebase Manual Setup

These steps must be done by you in the Firebase Console / CLI with your own Google account — they cannot be automated on your behalf (project creation, billing, and app registration all require an authenticated owner action).

## 1. Create the project

1. Go to https://console.firebase.google.com → **Add project**.
2. Name it (e.g. `cricket-turf-manager`) → choose whether to enable Google Analytics (optional) → **Create**.

## 2. Enable Authentication

1. Console → Build → **Authentication** → Get started.
2. Sign-in method tab → enable **Email/Password**.
   - (Phone auth was considered but skipped for now — it requires the Blaze billing plan up front; email/password works on the free Spark plan. Can be added later if wanted.)

## 3. Create Firestore

1. Console → Build → **Firestore Database** → Create database.
2. Choose **Production mode** (we ship our own security rules — see `firebase/firestore.rules`)./
3. Pick a region close to your players (e.g. `asia-south1` for India). **This cannot be changed later**, choose carefully.

## 4. Enable Storage

1. Console → Build → **Storage** → Get started.
2. Production mode, same region as Firestore. Used for player profile photos.

## 5. Cloud Messaging (FCM)

No separate "enable" step for Android — it's on by default once you register an Android app (step 6). The app already requests notification permission and registers device tokens on sign-in (`mobile/lib/features/notifications/data/fcm_client.dart`), and `mobile/ios/Runner/Info.plist` already declares the `remote-notification` background mode.

iOS push additionally requires, once you're ready to test it:

1. An Apple Developer Program account and an APNs key/certificate uploaded under Project Settings → Cloud Messaging → Apple app configuration.
2. Opening `mobile/ios/Runner.xcworkspace` in Xcode and adding the **Push Notifications** capability (Signing & Capabilities tab) — this is the one piece we can't generate from a text editor, since it writes the `aps-environment` entitlement and re-signs the project file in a way that needs Xcode itself.

Both can be deferred — Android push and the in-app notification inbox work without them.

## 6. Register your apps & get config files

In Project Settings → General → "Add app":

- **Android**: enter a package name (e.g. `com.yourdomain.cricketturf`) → download `google-services.json` → place at `mobile/android/app/google-services.json`.
- **iOS**: enter a bundle ID (e.g. `com.yourdomain.cricketturf`) → download `GoogleService-Info.plist` → place at `mobile/ios/Runner/GoogleService-Info.plist`.
- **Web**: register the web-admin app → copy the `firebaseConfig` object into `web-admin/src/firebase.ts` (or `.env` variables it reads).

**Preferred automated path** once the Flutter SDK is installed:

```bash
dart pub global activate flutterfire_cli
firebase login          # your Google account
cd mobile
flutterfire configure   # registers Android/iOS/web apps and generates firebase_options.dart
```

Also run, from the repo root or `firebase/` directory:

```bash
firebase login
firebase use --add      # select the project you created in step 1
```

so `firebase deploy` targets the right project.

## 7. Upgrade to the Blaze plan (needed for Cloud Functions)

Console → Usage and billing → Modify plan → **Blaze (pay-as-you-go)**. Cloud Functions' free-tier HTTP/trigger allowance is very limited on the free Spark plan; Blaze is required to deploy `firebase/functions`. At this app's scale (a friend group, a few matches a week) actual cost should be a few dollars a month at most, but the upgrade itself is a manual step only you can do (requires attaching a billing account).

## 8. Deploy rules & functions

```bash
cd firebase
firebase deploy --only firestore:rules,storage,firestore:indexes
cd functions && npm install && cd ..
firebase deploy --only functions
```

## 9. Bootstrap the first admin

No admin exists yet to use the in-app "promote to admin" flow, so the very first admin custom claim must be set via a one-time trusted script using your own Firebase Admin SDK service account key (Project Settings → Service Accounts → Generate new private key). See `firebase/functions/scripts/bootstrapAdmin.ts` (added in M3) for the exact script — run it once, then use the in-app `setUserRole` callable for all subsequent promotions/demotions.
