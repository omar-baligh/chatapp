# Calling testing and deployment

## Backend boundaries

- Firebase Auth, Firestore chat/friends/profiles, and `firebase_messaging`
  remain in use.
- Supabase stores call records and delivers call-state updates through private
  Realtime Postgres Changes streams.
- LiveKit continues to manage WebRTC negotiation. This app does not exchange
  raw SDP offers/answers or ICE candidates itself.
- `create-call`, `livekit-token`, and `dispatch-fcm` are Supabase Edge
  Functions. They validate Firebase ID tokens; server keys never enter Flutter.
- FCM device tokens remain in Firestore at `Users/{uid}.fcmTokens`.

## Configure Supabase

Follow [SUPABASE_SETUP.md](SUPABASE_SETUP.md) to create/link the project under
the requested organization and configure Firebase third-party authentication.
In Realtime settings, disable public channel access.
Add the Firebase `role: authenticated` custom claim to users as described in
[SUPABASE_SETUP.md](SUPABASE_SETUP.md); Realtime rejects Firebase ID tokens
without the `role` and `exp` claims.

Add these values in Supabase **Edge Functions > Secrets**:

- `FIREBASE_PROJECT_ID=chatapp1-a4709`
- `FIREBASE_SERVICE_ACCOUNT_JSON`: the Firebase service-account JSON, with
  Firestore read and FCM send access
- `LIVEKIT_API_KEY`
- `LIVEKIT_API_SECRET`
- `LIVEKIT_URL`

Supabase supplies `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to Edge
Functions. Keep all service-account and LiveKit secrets out of the repository
and Flutter build defines.

Deploy after linking the project:

```powershell
supabase db push
supabase functions deploy create-call
supabase functions deploy livekit-token
supabase functions deploy dispatch-fcm
```

The functions set `verify_jwt = false` because they receive Firebase-issued
tokens, not Supabase Auth tokens. Each function verifies the Firebase token
signature, issuer, and audience before doing any work.

## Configure and run Flutter

Use the Supabase project URL and publishable key from the project dashboard:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

For production builds, pass the same defines to `flutter build web --release`
or `flutter build appbundle --release`. The publishable key is public; never
use a Supabase `service_role` key in Flutter.

## Step-by-step verification

### A. Call signaling

1. Confirm `supabase db push` completed and `public.calls` plus the
   `accept_call`, `decline_call`, `cancel_call`, `end_call`, and
   `mark_call_missed` RPCs exist.
2. Sign in with two Firebase accounts on separate devices. Start a call and
   verify the receiver sees it without a Firestore `calls` document being
   created.
3. Accept, decline, cancel, end, and let a call expire. Check that the call
   row changes and both clients receive the change through Realtime.
4. Repeat with a group: all members should ring, the first answer should
   connect, later members should join, and a non-caller should be able to leave
   without ending the call.
5. Verify an unrelated Firebase user cannot select a call, join a calls
   Realtime stream, or invoke the RPCs.

Check Flutter logs for `Invalid JWT`, `JWT expired`, `CHANNEL_ERROR`,
`TIMED_OUT`, and RLS/permission errors. Check Supabase **Database > Logs** and
**Realtime > Logs** for denied table reads, missing publication entries, or
failed channel authorization. Do not solve an RLS error by making the calls
table or Realtime channels public.

### B. FCM dispatch

1. Confirm an Android/iOS device token is still saved in Firebase Firestore at
   `Users/{uid}.fcmTokens`.
2. Send a call and a direct/group message while the recipient app is
   backgrounded. Verify notifications arrive and tapping an incoming-call
   notification loads the call from Supabase.
3. Check Supabase Edge Function logs for `dispatch-fcm`. Verify invalid tokens
   or Firebase permission errors are reported there, not in client logs.
4. Check Firebase Cloud Messaging delivery reports and confirm the service
   account has access to the Firebase project.
5. On Android, launch the updated app once so it creates the `incoming_calls`
   notification channel, then test a background call notification. Android
   channel sound is controlled by system notification settings and can be
   muted by the user.
6. On iOS, background call notifications use the system default notification
   sound. Silent mode, Focus, or notification settings can suppress it.
   Foreground calls use the bundled ringtone through the in-app player.
7. On web, allow the page to receive a user interaction so browser audio can
   unlock. Browsers do not provide apps a way to play a custom sound from a
   background web push notification; that sound behavior is controlled by the
   browser and operating system.

Common errors include `FIREBASE_SERVICE_ACCOUNT_JSON is not configured`,
service-account project mismatch, Google OAuth `invalid_grant`, Firestore
`PERMISSION_DENIED`, and FCM `UNREGISTERED`/`SENDER_ID_MISMATCH`.

### C. LiveKit token and Spark cleanup

1. Verify `livekit-token` returns a token only for a participant in an active
   call and for that call's exact room.
2. Check Edge Function logs for missing LiveKit secrets, unauthorized
   participants, and expired/ended calls.
3. Confirm `lib/` no longer imports `cloud_functions` or invokes
   `httpsCallable`; Firebase Auth, Firestore chat, and FCM client setup should
   still work.
4. Verify call expiry is handled by the call timeout RPC; Firebase scheduled
   Functions are no longer part of the call path.

## Local validation

```powershell
flutter pub get
flutter analyze
flutter test
flutter build web --release `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

To publish to the existing Firebase Hosting sites:

```powershell
firebase deploy --only hosting:main,hosting:backup --project chatapp1-a4709
```
