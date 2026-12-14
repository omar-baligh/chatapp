import 'package:firebase_auth/firebase_auth.dart';

import 'package:livekit_client/livekit_client.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';
import '../../domain/repositories/call_repository.dart';
import '../datasources/call_remote_data_source.dart';
import '../models/call_model.dart';

class CallRepositoryImpl implements CallRepository {
  final CallRemoteDataSource _callRemoteDataSource;
  final FirebaseAuth _auth;

  CallRepositoryImpl({
    CallRemoteDataSource? callRemoteDataSource,
    FirebaseAuth? auth,
  }) : _callRemoteDataSource =
           callRemoteDataSource ?? CallRemoteDataSourceImpl(),
       _auth = auth ?? FirebaseAuth.instance;

  @override
  Future<CallEntity> startCall({
    required String receiverId,
    required String receiverName,
    String? receiverPhoto,
    required String conversationId,
    required CallType callType,
    List<String> receiverIds = const [],
    String? groupId,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception('No user currently logged in.');
    }

    final String callerId = currentUser.uid;
    final isGroupCall = groupId != null;
    final recipients = isGroupCall
        ? receiverIds
              .where((id) => id.isNotEmpty && id != callerId)
              .toSet()
              .toList()
        : [receiverId];
    if (recipients.isEmpty) {
      throw Exception('A call needs at least one recipient.');
    }
    final String callerName = currentUser.displayName?.trim().isNotEmpty == true
        ? currentUser.displayName!.trim()
        : (currentUser.email?.split('@').first ?? 'User');
    final String? callerPhoto = currentUser.photoURL;

    final String callId = '';
    final String roomName = 'call_pending';
    final now = DateTime.now();

    final CallModel callModel = CallModel(
      callId: callId,
      callerId: callerId,
      receiverId: isGroupCall ? '' : receiverId,
      receiverIds: recipients,
      conversationId: conversationId,
      groupId: groupId,
      isGroupCall: isGroupCall,
      roomName: roomName,
      callType: callType,
      status: CallStatus.ringing,
      createdAt: now,
      expiresAt: now.add(const Duration(seconds: 45)),
      callerName: callerName,
      callerPhoto: callerPhoto,
      receiverName: receiverName,
      receiverPhoto: receiverPhoto,
      participants: {callerId, ...recipients}.toList(),
    );

    return await _callRemoteDataSource.createCallRecord(callModel);
  }

  @override
  Future<void> acceptCall(String callId) {
    return _callRemoteDataSource.acceptCall(callId);
  }

  @override
  Future<void> rejectCall(String callId) {
    return _callRemoteDataSource.rejectCall(callId);
  }

  @override
  Future<void> cancelCall(String callId) {
    return _callRemoteDataSource.cancelCall(callId);
  }

  @override
  Future<void> endCall(String callId, {int? durationSeconds}) {
    return _callRemoteDataSource.endCall(
      callId,
      durationSeconds: durationSeconds,
    );
  }

  @override
  Future<void> markCallMissed(String callId) {
    return _callRemoteDataSource.markCallMissed(callId);
  }

  @override
  Stream<List<CallEntity>> getIncomingCalls(String currentUserId) {
    return _callRemoteDataSource.listenToIncomingCalls(currentUserId);
  }

  @override
  Stream<List<CallEntity>> getCallHistory(String currentUserId) {
    return _callRemoteDataSource.getCallHistory(currentUserId);
  }

  @override
  Stream<CallEntity?> listenToCallState(String callId) {
    return _callRemoteDataSource.listenToCallState(callId);
  }

  @override
  Future<({String serverUrl, String token, String roomName})>
  requestLiveKitCredentials({
    required String callId,
    required String roomName,
  }) {
    return _callRemoteDataSource.requestLiveKitCredentials(
      callId: callId,
      roomName: roomName,
    );
  }

  @override
  Future<Room> joinLiveKitRoom({
    required String serverUrl,
    required String token,
  }) async {
    const roomOptions = RoomOptions(
      adaptiveStream: true,
      dynacast: true,
      defaultCameraCaptureOptions: CameraCaptureOptions(
        maxFrameRate: 30,
        params: VideoParametersPresets.h720_169,
      ),
      defaultAudioPublishOptions: AudioPublishOptions(dtx: true),
    );

    final room = Room(roomOptions: roomOptions);
    await room.connect(serverUrl, token);
    return room;
  }

  @override
  Future<void> leaveLiveKitRoom(Room room) async {
    await room.disconnect();
    await room.dispose();
  }

  @override
  Future<bool> toggleMicrophone(Room room, {bool? enabled}) async {
    final localParticipant = room.localParticipant;
    if (localParticipant == null) return false;

    final targetState = enabled ?? !localParticipant.isMicrophoneEnabled();
    await localParticipant.setMicrophoneEnabled(targetState);
    return localParticipant.isMicrophoneEnabled();
  }

  @override
  Future<bool> toggleCamera(Room room, {bool? enabled}) async {
    final localParticipant = room.localParticipant;
    if (localParticipant == null) return false;

    final targetState = enabled ?? !localParticipant.isCameraEnabled();
    await localParticipant.setCameraEnabled(targetState);
    return localParticipant.isCameraEnabled();
  }

  @override
  Future<void> switchCamera(Room room) async {
    final devices = await Hardware.instance.videoInputs();
    if (devices.length < 2) return;

    final selected = Hardware.instance.selectedVideoInput;
    var selectedIndex = selected == null ? -1 : devices.indexOf(selected);
    if (selectedIndex < 0) {
      selectedIndex = 0;
    } else {
      selectedIndex = (selectedIndex + 1) % devices.length;
    }

    await room.setVideoInputDevice(devices[selectedIndex]);
  }
}
