import 'package:livekit_client/livekit_client.dart';
import '../entities/call_entity.dart';
import '../entities/call_status.dart';

abstract class CallRepository {
  Future<CallEntity> startCall({
    required String receiverId,
    required String receiverName,
    String? receiverPhoto,
    required String conversationId,
    required CallType callType,
    List<String> receiverIds = const [],
    String? groupId,
  });

  Future<void> acceptCall(String callId);
  Future<void> rejectCall(String callId);
  Future<void> cancelCall(String callId);
  Future<void> endCall(String callId, {int? durationSeconds});
  Future<void> markCallMissed(String callId);

  Stream<List<CallEntity>> getIncomingCalls(String currentUserId);
  Stream<List<CallEntity>> getCallHistory(String currentUserId);
  Stream<CallEntity?> listenToCallState(String callId);

  Future<({String serverUrl, String token, String roomName})>
  requestLiveKitCredentials({required String callId, required String roomName});

  Future<Room> joinLiveKitRoom({
    required String serverUrl,
    required String token,
  });

  Future<void> leaveLiveKitRoom(Room room);
  Future<bool> toggleMicrophone(Room room, {bool? enabled});
  Future<bool> toggleCamera(Room room, {bool? enabled});
  Future<void> switchCamera(Room room);
}
