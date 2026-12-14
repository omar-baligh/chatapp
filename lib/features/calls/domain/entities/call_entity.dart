import 'call_status.dart';

class CallEntity {
  final String callId;
  final String callerId;
  final String receiverId;
  final List<String> receiverIds;
  final String conversationId;
  final String? groupId;
  final bool isGroupCall;
  final String roomName;
  final CallType callType;
  final CallStatus status;
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? endedAt;
  final DateTime? expiresAt;
  final int durationSeconds;
  final String callerName;
  final String? callerPhoto;
  final String receiverName;
  final String? receiverPhoto;
  final List<String> participants;
  final List<String> acceptedParticipantIds;
  final List<String> declinedParticipantIds;

  const CallEntity({
    required this.callId,
    required this.callerId,
    required this.receiverId,
    this.receiverIds = const [],
    required this.conversationId,
    this.groupId,
    this.isGroupCall = false,
    required this.roomName,
    required this.callType,
    required this.status,
    required this.createdAt,
    this.acceptedAt,
    this.endedAt,
    this.expiresAt,
    this.durationSeconds = 0,
    required this.callerName,
    this.callerPhoto,
    required this.receiverName,
    this.receiverPhoto,
    required this.participants,
    this.acceptedParticipantIds = const [],
    this.declinedParticipantIds = const [],
  });

  CallEntity copyWith({
    String? callId,
    String? callerId,
    String? receiverId,
    List<String>? receiverIds,
    String? conversationId,
    String? groupId,
    bool? isGroupCall,
    String? roomName,
    CallType? callType,
    CallStatus? status,
    DateTime? createdAt,
    DateTime? acceptedAt,
    DateTime? endedAt,
    DateTime? expiresAt,
    int? durationSeconds,
    String? callerName,
    String? callerPhoto,
    String? receiverName,
    String? receiverPhoto,
    List<String>? participants,
    List<String>? acceptedParticipantIds,
    List<String>? declinedParticipantIds,
  }) {
    return CallEntity(
      callId: callId ?? this.callId,
      callerId: callerId ?? this.callerId,
      receiverId: receiverId ?? this.receiverId,
      receiverIds: receiverIds ?? this.receiverIds,
      conversationId: conversationId ?? this.conversationId,
      groupId: groupId ?? this.groupId,
      isGroupCall: isGroupCall ?? this.isGroupCall,
      roomName: roomName ?? this.roomName,
      callType: callType ?? this.callType,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      endedAt: endedAt ?? this.endedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      callerName: callerName ?? this.callerName,
      callerPhoto: callerPhoto ?? this.callerPhoto,
      receiverName: receiverName ?? this.receiverName,
      receiverPhoto: receiverPhoto ?? this.receiverPhoto,
      participants: participants ?? this.participants,
      acceptedParticipantIds:
          acceptedParticipantIds ?? this.acceptedParticipantIds,
      declinedParticipantIds:
          declinedParticipantIds ?? this.declinedParticipantIds,
    );
  }
}
