import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';

class CallModel extends CallEntity {
  const CallModel({
    required super.callId,
    required super.callerId,
    required super.receiverId,
    required super.conversationId,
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
  });

  factory CallModel.fromFirestore(DocumentSnapshot doc) {
    final data = Map<String, dynamic>.from(doc.data() as Map? ?? {});

    return CallModel(
      callId: doc.id,
      callerId: data['callerId'] as String? ?? '',
      receiverId: data['receiverId'] as String? ?? '',
      conversationId: data['conversationId'] as String? ?? '',
      roomName: data['roomName'] as String? ?? '',
      callType: CallTypeX.fromString(data['callType'] as String? ?? 'audio'),
      status: CallStatusX.fromString(data['status'] as String? ?? 'ringing'),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      acceptedAt: (data['acceptedAt'] as Timestamp?)?.toDate(),
      endedAt: (data['endedAt'] as Timestamp?)?.toDate(),
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
      callerName: data['callerName'] as String? ?? 'Caller',
      callerPhoto: data['callerPhoto'] as String?,
      receiverName: data['receiverName'] as String? ?? 'Receiver',
      receiverPhoto: data['receiverPhoto'] as String?,
      participants: List<String>.from(data['participants'] ?? const []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'callerId': callerId,
      'receiverId': receiverId,
      'conversationId': conversationId,
      'roomName': roomName,
      'callType': callType.toShortString(),
      'status': status.toShortString(),
      'createdAt': Timestamp.fromDate(createdAt),
      'acceptedAt': acceptedAt != null ? Timestamp.fromDate(acceptedAt!) : null,
      'endedAt': endedAt != null ? Timestamp.fromDate(endedAt!) : null,
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'durationSeconds': durationSeconds,
      'callerName': callerName,
      'callerPhoto': callerPhoto,
      'receiverName': receiverName,
      'receiverPhoto': receiverPhoto,
      'participants': participants,
    };
  }

  factory CallModel.fromEntity(CallEntity entity) {
    return CallModel(
      callId: entity.callId,
      callerId: entity.callerId,
      receiverId: entity.receiverId,
      conversationId: entity.conversationId,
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
    );
  }
}
