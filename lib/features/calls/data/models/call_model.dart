import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';

class CallModel extends CallEntity {
  const CallModel({
    required super.callId,
    required super.callerId,
    required super.receiverId,
    super.receiverIds = const [],
    required super.conversationId,
    super.groupId,
    super.isGroupCall = false,
    required super.roomName,
    required super.callType,
    required super.status,
    required super.createdAt,
    super.acceptedAt,
    super.endedAt,
    super.expiresAt,
    super.durationSeconds = 0,
    required super.callerName,
    super.callerPhoto,
    required super.receiverName,
    super.receiverPhoto,
    required super.participants,
    super.acceptedParticipantIds = const [],
    super.declinedParticipantIds = const [],
  });

  factory CallModel.fromMap(Map<String, dynamic> data) {
    final receiverId = data['receiver_id'] as String? ?? '';
    final expiresAt = _dateTimeFrom(data['expires_at']);
    final status = CallStatusX.fromString(
      data['status'] as String? ?? 'ringing',
    );
    final isExpiredRingingCall =
        status == CallStatus.ringing &&
        expiresAt != null &&
        !expiresAt.isAfter(DateTime.now());

    return CallModel(
      callId: data['id']?.toString() ?? '',
      callerId: data['caller_id'] as String? ?? '',
      receiverId: receiverId,
      receiverIds: List<String>.from(
        data['receiver_ids'] ?? (receiverId.isEmpty ? const [] : [receiverId]),
      ),
      conversationId: data['conversation_id'] as String? ?? '',
      groupId: data['group_id'] as String?,
      isGroupCall: data['is_group_call'] as bool? ?? data['group_id'] is String,
      roomName: data['room_name'] as String? ?? '',
      callType: CallTypeX.fromString(data['call_type'] as String? ?? 'audio'),
      status: isExpiredRingingCall ? CallStatus.missed : status,
      createdAt: _dateTimeFrom(data['created_at']) ?? DateTime.now(),
      acceptedAt: _dateTimeFrom(data['accepted_at']),
      endedAt: _dateTimeFrom(data['ended_at']),
      expiresAt: expiresAt,
      durationSeconds: (data['duration_seconds'] as num?)?.toInt() ?? 0,
      callerName: data['caller_name'] as String? ?? 'Caller',
      callerPhoto: data['caller_photo'] as String?,
      receiverName: data['receiver_name'] as String? ?? 'Receiver',
      receiverPhoto: data['receiver_photo'] as String?,
      participants: List<String>.from(data['participants'] ?? const []),
      acceptedParticipantIds: List<String>.from(
        data['accepted_participant_ids'] ?? const [],
      ),
      declinedParticipantIds: List<String>.from(
        data['declined_participant_ids'] ?? const [],
      ),
    );
  }

  static DateTime? _dateTimeFrom(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'caller_id': callerId,
      'receiver_id': receiverId,
      'receiver_ids': receiverIds,
      'conversation_id': conversationId,
      'group_id': groupId,
      'is_group_call': isGroupCall,
      'call_type': callType.toShortString(),
      'status': status.toShortString(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'accepted_at': acceptedAt?.toUtc().toIso8601String(),
      'ended_at': endedAt?.toUtc().toIso8601String(),
      'expires_at': expiresAt?.toUtc().toIso8601String(),
      'duration_seconds': durationSeconds,
      'caller_name': callerName,
      'caller_photo': callerPhoto,
      'receiver_name': receiverName,
      'receiver_photo': receiverPhoto,
      'participants': participants,
      'accepted_participant_ids': acceptedParticipantIds,
      'declined_participant_ids': declinedParticipantIds,
    };
  }

  factory CallModel.fromEntity(CallEntity entity) {
    return CallModel(
      callId: entity.callId,
      callerId: entity.callerId,
      receiverId: entity.receiverId,
      receiverIds: entity.receiverIds,
      conversationId: entity.conversationId,
      groupId: entity.groupId,
      isGroupCall: entity.isGroupCall,
      roomName: entity.roomName,
      callType: entity.callType,
      status: entity.status,
      createdAt: entity.createdAt,
      acceptedAt: entity.acceptedAt,
      endedAt: entity.endedAt,
      expiresAt: entity.expiresAt,
      durationSeconds: entity.durationSeconds,
      callerName: entity.callerName,
      callerPhoto: entity.callerPhoto,
      receiverName: entity.receiverName,
      receiverPhoto: entity.receiverPhoto,
      participants: entity.participants,
      acceptedParticipantIds: entity.acceptedParticipantIds,
      declinedParticipantIds: entity.declinedParticipantIds,
    );
  }
}
