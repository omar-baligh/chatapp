import 'call_status.dart';

class CallEntity {
  final String callId;
  final String callerId;
  final String receiverId;
  final String conversationId;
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

  const CallEntity({
    required this.callId,
    required this.callerId,
    required this.receiverId,
    required this.conversationId,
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
  });

  CallEntity copyWith({
    String? callId,
    String? callerId,
    String? receiverId,
    String? conversationId,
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
  }) {
    return CallEntity(
      callId: callId ?? this.callId,
      callerId: callerId ?? this.callerId,
      receiverId: receiverId ?? this.receiverId,
      conversationId: conversationId ?? this.conversationId,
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
    );
  }
}
