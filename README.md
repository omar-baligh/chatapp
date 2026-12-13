# chatapp1

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Message notifications and presence

The app stores FCM device tokens in `Users/{uid}.fcmTokens`. A Cloud Function
sends a push notification when a direct or group message is created. Foreground
messages appear as an in-app notification. The chat header shows a contact's
online state; heartbeats mark abandoned sessions offline after two minutes.

To enable push notifications:

1. Enable Cloud Messaging for the Firebase project and configure APNs for iOS.
2. Deploy the message trigger with the Firebase CLI from the project root:
   `firebase deploy --only functions --project chatapp1-a4709`
3. Cloud Functions deployment requires the Firebase project to be on the
   Blaze plan. Android users are prompted to allow notifications at runtime.
