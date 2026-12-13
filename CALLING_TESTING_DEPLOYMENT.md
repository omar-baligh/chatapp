# Calling Testing and Deployment

## Android configuration

- Minimum Android SDK is 24.
- `AndroidManifest.xml` includes Internet, camera, microphone, audio settings,
  network, Bluetooth, notification, and notification-channel configuration.
- `MainActivity` creates the `fcm_default_channel` high-priority notification
  channel.
- Grant camera, microphone, and notification permissions at runtime.

## Web configuration

- Call and FCM pages require HTTPS in production.
- Browser users must grant camera and microphone permissions.
- `web/firebase-messaging-sw.js` handles FCM service-worker registration.
- Production notification behavior depends on browser support and is not
  identical to Android.

## Call lifecycle

- Ringing calls expire after 45 seconds and are marked `missed`.
- Reject, cancel, end, participant-disconnect, and network-disconnect paths
  update Firestore and clean up the LiveKit room.
- Logging out emits `LeaveCallRoom` and disconnects local media.
- Call acceptance uses a Firestore transaction to prevent multiple acceptance.

## Practical test matrix

1. Android to Android audio call.
2. Android to Android video call.
3. Android to Web video call.
4. Web to Web video call.
5. Foreground incoming call.
6. Background incoming call and notification tap.
7. Terminated-app notification, subject to Android and browser limitations.
8. Accept, reject, cancel, timeout, and end behavior.
9. Microphone, camera, and camera-switch controls.
10. Network disconnection and LiveKit reconnection.
11. Unauthorized LiveKit token request.
12. Invalid or expired call ID.
13. Two physical devices with separate Firebase accounts.

## Local validation

```powershell
cd C:\Users\OmarBaligh\StudioProjects\chatapp1
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build web
```

## Firebase deployment

The Cloud Functions deployment requires a Blaze-enabled Firebase project.

```powershell
cd C:\Users\OmarBaligh\StudioProjects\chatapp1\functions
npm install
npm run build

cd ..
firebase login
firebase use chatapp1-a4709
firebase deploy --only functions,firestore:rules
```

Configure the LiveKit values as Firebase secrets before deployment. The
Firebase project must be on the Blaze plan to enable Secret Manager and Cloud
Functions:

```powershell
firebase functions:secrets:set LIVEKIT_API_KEY --project chatapp1-a4709
firebase functions:secrets:set LIVEKIT_API_SECRET --project chatapp1-a4709
firebase functions:secrets:set LIVEKIT_URL --project chatapp1-a4709
firebase deploy --only functions --project chatapp1-a4709
```

Never add LiveKit credentials to Flutter, source control, or `firebase.json`.

## Android release

Configure a release signing key, then build:

```powershell
flutter build appbundle --release
```

## Flutter Web hosting

```powershell
flutter build web --release
firebase deploy --only hosting
```

Deploy Hosting over HTTPS. Firebase Hosting provides TLS and service-worker
delivery suitable for browser WebRTC and FCM testing.

## Cost boundaries

- Firebase Authentication, Firestore, and Hosting may include free usage
  tiers, but limits and billing eligibility vary by project usage.
- Firebase Callable Functions and scheduled Functions require checking
  billing, invocation, execution, and network usage costs.
- LiveKit Cloud usage is billed according to participant-minutes, egress,
  recording, and active-feature usage.
- Self-hosted LiveKit adds server, bandwidth, certificate, backup,
  monitoring, and maintenance costs.
