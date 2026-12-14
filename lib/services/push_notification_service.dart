import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../features/calls/data/models/call_model.dart';
import '../features/calls/domain/entities/call_status.dart';
import '../features/calls/domain/entities/call_entity.dart';
import 'supabase_service.dart';

final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<String>? _tokenSubscription;
  String? _activeUserId;
  String? _registeredId;
  final Set<String> _handledCallIds = <String>{};
  void Function(CallEntity call)? onIncomingCall;

  bool get _isSupportedPlatform =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> start(String userId) async {
    if (!_isSupportedPlatform) return;

    _activeUserId = userId;
    _messageSubscription ??= FirebaseMessaging.onMessage.listen(
      _showForegroundNotification,
    );
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);
    unawaited(_handleInitialMessage());
    _tokenSubscription ??= _messaging.onRegistered.listen((registrationId) {
      _registeredId = registrationId;
      final activeUserId = _activeUserId;
      if (activeUserId != null) {
        unawaited(_saveTokenSafely(activeUserId, registrationId));
      }
    });

    final settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    if (!kIsWeb && _activeUserId == userId) {
      await _messaging.register();
    } else if (kIsWeb && _activeUserId == userId) {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveToken(userId, token);
      }
    }
  }

  Future<void> stop(String userId) async {
    if (!_isSupportedPlatform) return;

    if (_activeUserId == userId) {
      _activeUserId = null;
    }
    await _messageSubscription?.cancel();
    _messageSubscription = null;
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;

    final registrationId = _registeredId;
    if (registrationId != null) {
      await _firestore.collection('Users').doc(userId).update({
        'fcmTokens': FieldValue.arrayRemove([registrationId]),
      });
    }
    _registeredId = null;
    await _messaging.unregister();
  }

  Future<void> _saveToken(String userId, String token) {
    return _firestore.collection('Users').doc(userId).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
    }, SetOptions(merge: true));
  }

  Future<void> _handleInitialMessage() async {
    try {
      final message = await _messaging.getInitialMessage();
      if (message != null) await _handleNotificationTap(message);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  Future<void> _saveTokenSafely(String userId, String token) async {
    try {
      await _saveToken(userId, token);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  void _showForegroundNotification(RemoteMessage message) {
    if (message.data['type'] == 'incoming_call') {
      _handleIncomingCallMessage(message);
      return;
    }
    final notification = message.notification;
    final title = notification?.title ?? 'New message';
    final body = notification?.body ?? message.data['message'] as String? ?? '';
    rootScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(body.isEmpty ? title : '$title: $body')),
    );
  }

  Future<void> _handleIncomingCallMessage(RemoteMessage message) async {
    final callId = message.data['callId'];
    if (callId is! String || callId.isEmpty || !_handledCallIds.add(callId)) {
      return;
    }
    try {
      final row = await SupabaseService.client
          .from('calls')
          .select()
          .eq('id', callId)
          .maybeSingle();
      if (row == null) return;
      final call = CallModel.fromMap(row);
      final isActiveGroupCall =
          call.isGroupCall && call.status == CallStatus.accepted;
      if (call.status != CallStatus.ringing && !isActiveGroupCall) return;
      if (_activeUserId == null ||
          !call.receiverIds.contains(_activeUserId) ||
          call.acceptedParticipantIds.contains(_activeUserId) ||
          call.declinedParticipantIds.contains(_activeUserId)) {
        return;
      }

      onIncomingCall?.call(call);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  Future<void> _handleNotificationTap(RemoteMessage message) async {
    if (message.data['type'] == 'incoming_call') {
      await _handleIncomingCallMessage(message);
    }
  }

  void _reportError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
  }
}
