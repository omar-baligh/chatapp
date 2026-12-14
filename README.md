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

The app stores FCM device tokens in `Users/{uid}.fcmTokens`. A Supabase Edge
Function dispatches a push notification after a direct/group message is created.
Foreground messages appear as an in-app notification. The chat header shows a
contact's online state; heartbeats mark abandoned sessions offline after two
minutes.

To enable push notifications:

1. Enable Cloud Messaging for the Firebase project and configure APNs for iOS.
2. Deploy the Supabase `dispatch-fcm` Edge Function as documented in
   [SUPABASE_SETUP.md](SUPABASE_SETUP.md). Firebase Messaging remains the client
   SDK; only server-side dispatch moves to Supabase.
3. Android users are prompted to allow notifications at runtime.

## Friend requests

Friend requests are stored in Firestore's `friend_requests` collection with
`senderId`, `receiverId`, and a `status`. Open **Friend Requests** from the
home drawer to view pending requests in separate **Received** and **Sent**
tabs. Received requests can be accepted or declined; accepting adds both users
to each other's `Users/{uid}/friends` subcollection.
