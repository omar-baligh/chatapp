import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static const String _url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://oilbkzrfqdhvcwjpsbvr.supabase.co',
  );
  static const String _publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_Gqp900AagF-7wz2FrNI_ZA_sZmSI2lQ',
  );

  static SupabaseClient? _client;

  static bool get isConfigured => _client != null;

  static SupabaseClient get client {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Call services are not configured. Provide SUPABASE_URL and '
        'SUPABASE_PUBLISHABLE_KEY at build time.',
      );
    }
    return client;
  }

  static Future<void> initialize() async {
    if (_url.isEmpty && _publishableKey.isEmpty) {
      debugPrint(
        'Supabase call services are disabled: build-time configuration is missing.',
      );
      return;
    }
    if (_url.isEmpty || _publishableKey.isEmpty) {
      throw StateError(
        'Both SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY must be configured.',
      );
    }

    await Supabase.initialize(
      url: _url,
      publishableKey: _publishableKey,
      debug: kDebugMode,
      accessToken: () async {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) return null;
        return user.getIdToken();
      },
    );
    _client = Supabase.instance.client;
  }

  static Future<void> dispatchFcmNotification(
    Map<String, dynamic> payload,
  ) async {
    final configuredClient = _client;
    if (configuredClient == null) {
      _reportError(
        StateError('FCM dispatch skipped because Supabase is not configured.'),
        StackTrace.current,
      );
      return;
    }

    try {
      await configuredClient.functions.invoke('dispatch-fcm', body: payload);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  static void _reportError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'Supabase call services',
      ),
    );
  }
}
