import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../services/presence_service.dart';
import '../services/push_notification_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? getCurrentUser() {
    return _auth.currentUser;
  }

  Future<UserCredential> signInWithEmailPassword(
    String email,
    String password,
  ) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final docRef = _firestore
          .collection("Users")
          .doc(userCredential.user!.uid);
      final existingDoc = await docRef.get();
      final String resolvedName =
          (existingDoc.data()?["displayName"] as String?)?.trim().isNotEmpty ==
              true
          ? existingDoc.data()!["displayName"]
          : (userCredential.user!.displayName?.trim().isNotEmpty == true
                ? userCredential.user!.displayName!
                : email.split('@').first);

      await docRef.set({
        'uid': userCredential.user!.uid,
        'email': email,
        'displayName': resolvedName,
      }, SetOptions(merge: true));

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.code);
    }
  }

  Future<UserCredential> signUpWithEmailPassword(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      UserCredential userCredential = await _auth
          .createUserWithEmailAndPassword(email: email, password: password);

      final String resolvedName = displayName.trim().isNotEmpty
          ? displayName.trim()
          : email.split('@').first;

      await userCredential.user!.updateDisplayName(resolvedName);

      await _firestore.collection("Users").doc(userCredential.user!.uid).set({
        'uid': userCredential.user!.uid,
        'email': email,
        'displayName': resolvedName,
      });

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.code);
    }
  }

  Future<void> signOut() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        await PresenceService().setStatus(user.uid, isOnline: false);
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stackTrace),
        );
      }
      try {
        await PushNotificationService.instance.stop(user.uid);
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stackTrace),
        );
      }
    }
    await _auth.signOut();
  }
}
