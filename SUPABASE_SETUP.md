# Supabase setup for call services

Firebase remains the application's authentication, Firestore, and FCM provider.
Supabase is being introduced only for call signaling and related server-side
call services. This setup does not migrate chat, friends, profiles, or messages.

## Create and link the Supabase project

1. In the [Supabase organization](https://supabase.com/dashboard/org/hkvkpisltibpupuffdso),
   create a project for call services. Choose a region near the app's users and
   save the database password in a password manager.
2. In that project's **Authentication > Third-Party Auth**, add Firebase and
   set the Firebase project ID to `chatapp1-a4709`.
3. In **Realtime > Settings**, disable public channel access. Call channels
   must be private and protected by RLS policies.
4. Copy the Supabase project reference, project URL, and publishable key. Do not
   put the database password, `service_role` key, LiveKit secret, or Firebase
   service-account key in Flutter or source control.
5. Link this repository to the new Supabase project:

   ```powershell
   supabase login
   supabase link --project-ref <supabase-project-reference>
   ```

   The project's local Supabase settings are in `supabase/config.toml`.

## Client configuration

The app is configured by default for this project using its client-safe
publishable key. You can override these defaults with build-time defines:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://<supabase-project-reference>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<supabase-publishable-key>
```

The publishable key is intended for clients. Never use a Supabase secret or
`service_role` key in Flutter.

Firebase Auth remains the identity provider. The Supabase client will pass the
current Firebase ID token through its `accessToken` callback. Database and
Realtime policies must check the token's Firebase issuer, audience, and user
subject as well as call membership. Policies cover the `anon` role because
Firebase ID tokens do not include Supabase's `role` claim by default; they also
restrict access to the `chatapp1-a4709` issuer/audience and the call
participants. Do not grant unrestricted access to the `anon` role. Never paste
or log a complete ID token.

Supabase Realtime requires a `role` claim in Firebase ID tokens. Add the
`authenticated` custom claim to existing Firebase users with the Admin SDK
script at `functions/scripts/assign-supabase-role.cjs`. Download a Firebase
service-account JSON with Firebase Authentication Admin permission, store it
outside the repository, and run in PowerShell:

```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS = 'C:\secure\chatapp1-service-account.json'
$env:FIREBASE_PROJECT_ID = 'chatapp1-a4709'
npm --prefix functions install
node functions\scripts\assign-supabase-role.cjs
```

The service account needs the Google Cloud IAM role
`roles/firebaseauth.admin`. If the script reports `PERMISSION_DENIED`, grant
that role to the service account in the Firebase project's Google Cloud IAM
settings and retry.

The script preserves existing custom claims. After it completes, sign out and
back in so Firebase issues a fresh ID token containing `role: authenticated`.
On Firebase Spark, rerun the script for newly created users; do not put the
service-account file in the app or source control.

## Apply database and Edge Function setup

The call schema and RLS rules are in
`supabase/migrations/20261214000000_call_signaling.sql`. After linking the
project, deploy the migration and functions:

```powershell
supabase db push
supabase functions deploy create-call
supabase functions deploy livekit-token
supabase functions deploy dispatch-fcm
```

In Supabase **Edge Functions > Secrets**, add:

- `FIREBASE_PROJECT_ID` = `chatapp1-a4709`
- `FIREBASE_SERVICE_ACCOUNT_JSON` = Firebase service-account JSON with the
  minimum Firestore-read and FCM-send permissions
- `LIVEKIT_API_KEY`
- `LIVEKIT_API_SECRET`
- `LIVEKIT_URL`

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are provided by the Supabase
Edge Function environment. Do not store service-account or LiveKit secrets in
this repository or pass them to Flutter.

## Verification

- Confirm the project appears under organization `hkvkpisltibpupuffdso` with
  `supabase projects list`.
- Confirm Firebase is enabled as the project's third-party auth provider with
  project ID `chatapp1-a4709`, and Realtime public access is disabled.
- Confirm `supabase db push` creates the `public.calls` table and the five
  call-state RPCs. The calls table must not be readable by users outside a
  call, and call Realtime streams must be private.
- Sign in with Firebase and verify `Invalid JWT`, `JWT expired`, and
  `No suitable key found` do not appear in Flutter or Realtime logs.
- After deploying the functions, inspect their Supabase Edge Function logs for
  missing secrets, service-account project mismatch, OAuth errors, or denied
  Firestore/FCM access.

If Supabase reports `Invalid JWT`, `JWT expired`, or `No suitable key found`,
check that the integration uses Firebase project ID `chatapp1-a4709` and that
the app provides a fresh Firebase ID token. If joining a private channel fails
with an authorization error, check Realtime's public-access setting and the
call-membership RLS policy before loosening any access rules.
