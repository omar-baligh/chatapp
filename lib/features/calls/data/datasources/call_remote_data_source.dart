import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../services/supabase_service.dart';
import '../../domain/entities/call_status.dart';
import '../models/call_model.dart';

abstract class CallRemoteDataSource {
  Future<CallModel> createCallRecord(CallModel callModel);
  Future<void> acceptCall(String callId);
  Future<void> rejectCall(String callId);
  Future<void> cancelCall(String callId);
  Future<void> endCall(String callId, {int? durationSeconds});
  Future<void> markCallMissed(String callId);
  Stream<List<CallModel>> listenToIncomingCalls(String currentUserId);
  Stream<List<CallModel>> getCallHistory(String currentUserId);
  Stream<CallModel?> listenToCallState(String callId);
  Future<CallModel?> getCallRecord(String callId);
  Future<({String serverUrl, String token, String roomName})>
  requestLiveKitCredentials({required String callId, required String roomName});
}

class CallRemoteDataSourceImpl implements CallRemoteDataSource {
  final SupabaseClient? supabaseClient;

  CallRemoteDataSourceImpl({this.supabaseClient});

  SupabaseClient get _client => supabaseClient ?? SupabaseService.client;

  @override
  Future<({String serverUrl, String token, String roomName})>
  requestLiveKitCredentials({
    required String callId,
    required String roomName,
  }) async {
    final response = await _client.functions.invoke(
      'livekit-token',
      body: {'callId': callId, 'roomName': roomName},
    );
    final data = _responseMap(response.data, 'LiveKit credentials');
    final serverUrl = data['serverUrl'] as String?;
    final token = data['token'] as String?;
    final returnedRoomName = data['roomName'] as String?;
    if (serverUrl == null ||
        serverUrl.isEmpty ||
        token == null ||
        token.isEmpty ||
        returnedRoomName != roomName) {
      throw const FormatException(
        'Invalid LiveKit credentials returned by Supabase.',
      );
    }
    return (serverUrl: serverUrl, token: token, roomName: roomName);
  }

  @override
  Future<CallModel> createCallRecord(CallModel callModel) async {
    final response = await _client.functions.invoke(
      'create-call',
      body: callModel.toMap(),
    );
    final call = CallModel.fromMap(
      _responseMap(response.data, 'Created call record'),
    );
    unawaited(
      SupabaseService.dispatchFcmNotification({
        'type': 'incoming_call',
        'callId': call.callId,
      }),
    );
    return call;
  }

  @override
  Future<void> acceptCall(String callId) async {
    await _client.rpc('accept_call', params: {'p_call_id': callId});
  }

  @override
  Future<void> rejectCall(String callId) async {
    await _client.rpc('decline_call', params: {'p_call_id': callId});
  }

  @override
  Future<void> cancelCall(String callId) async {
    await _client.rpc('cancel_call', params: {'p_call_id': callId});
  }

  @override
  Future<void> endCall(String callId, {int? durationSeconds}) async {
    await _client.rpc(
      'end_call',
      params: {'p_call_id': callId, 'p_duration_seconds': durationSeconds},
    );
  }

  @override
  Future<void> markCallMissed(String callId) async {
    await _client.rpc('mark_call_missed', params: {'p_call_id': callId});
  }

  @override
  Stream<List<CallModel>> listenToIncomingCalls(String currentUserId) {
    return _client.from('calls').stream(primaryKey: ['id'], private: true).map((
      rows,
    ) {
      final calls = rows
          .map(CallModel.fromMap)
          .where(
            (call) =>
                call.receiverIds.contains(currentUserId) &&
                (call.status == CallStatus.ringing ||
                    (call.isGroupCall && call.status == CallStatus.accepted)) &&
                !call.acceptedParticipantIds.contains(currentUserId) &&
                !call.declinedParticipantIds.contains(currentUserId),
          )
          .toList();
      calls.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return calls;
    });
  }

  @override
  Stream<List<CallModel>> getCallHistory(String currentUserId) {
    return _client.from('calls').stream(primaryKey: ['id'], private: true).map((
      rows,
    ) {
      final calls = rows.map(CallModel.fromMap).toList();
      calls.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return calls;
    });
  }

  @override
  Stream<CallModel?> listenToCallState(String callId) {
    return _client
        .from('calls')
        .stream(primaryKey: ['id'], private: true)
        .eq('id', callId)
        .map((rows) => rows.isEmpty ? null : CallModel.fromMap(rows.first));
  }

  @override
  Future<CallModel?> getCallRecord(String callId) async {
    final row = await _client
        .from('calls')
        .select()
        .eq('id', callId)
        .maybeSingle();
    return row == null ? null : CallModel.fromMap(row);
  }

  Map<String, dynamic> _responseMap(Object? response, String description) {
    if (response is Map<String, dynamic>) return response;
    if (response is Map) return Map<String, dynamic>.from(response);
    throw FormatException('$description returned an invalid response.');
  }
}
