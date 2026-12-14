import 'package:flutter_test/flutter_test.dart';
import 'package:chatapp1/features/calls/domain/entities/call_status.dart';
import 'package:chatapp1/features/calls/domain/entities/call_entity.dart';
import 'package:chatapp1/features/calls/data/models/call_model.dart';

void main() {
  test('App initial setup test', () {
    expect(true, isTrue);
  });

  test('Call status parsing covers terminal states', () {
    expect(CallStatusX.fromString('accepted'), CallStatus.accepted);
    expect(CallStatusX.fromString('rejected'), CallStatus.rejected);
    expect(CallStatusX.fromString('ended'), CallStatus.ended);
    expect(CallStatusX.fromString('missed'), CallStatus.missed);
    expect(CallStatusX.fromString('cancelled'), CallStatus.cancelled);
  });

  test('Call entity copyWith preserves call and updates status', () {
    final call = CallEntity(
      callId: 'call-1',
      callerId: 'caller',
      receiverId: 'receiver',
      conversationId: 'conversation',
      roomName: 'call_call-1',
      callType: CallType.audio,
      status: CallStatus.ringing,
      createdAt: DateTime(2026),
      callerName: 'Caller',
      receiverName: 'Receiver',
      participants: ['caller', 'receiver'],
    );

    final accepted = call.copyWith(status: CallStatus.accepted);

    expect(accepted.callId, 'call-1');
    expect(accepted.status, CallStatus.accepted);
    expect(call.status, CallStatus.ringing);
  });

  test('Group call copyWith preserves invite and acceptance lists', () {
    final call = CallEntity(
      callId: 'group-call',
      callerId: 'caller',
      receiverId: '',
      receiverIds: ['member-1', 'member-2'],
      conversationId: 'group-room',
      groupId: 'group-room',
      isGroupCall: true,
      roomName: 'call_group-call',
      callType: CallType.video,
      status: CallStatus.ringing,
      createdAt: DateTime(2026),
      callerName: 'Caller',
      receiverName: 'Group',
      participants: ['caller', 'member-1', 'member-2'],
    );

    final accepted = call.copyWith(
      status: CallStatus.accepted,
      acceptedParticipantIds: ['member-1'],
    );

    expect(accepted.isGroupCall, isTrue);
    expect(accepted.groupId, 'group-room');
    expect(accepted.receiverIds, ['member-1', 'member-2']);
    expect(accepted.acceptedParticipantIds, ['member-1']);
    expect(call.acceptedParticipantIds, isEmpty);
  });

  test('Call model reads Supabase row fields and timestamps', () {
    final call = CallModel.fromMap({
      'id': 'call-1',
      'caller_id': 'caller',
      'receiver_id': '',
      'receiver_ids': ['member-1', 'member-2'],
      'conversation_id': 'group-1',
      'group_id': 'group-1',
      'is_group_call': true,
      'room_name': 'call_call-1',
      'call_type': 'video',
      'status': 'accepted',
      'created_at': '2026-01-02T03:04:05.000Z',
      'accepted_at': '2026-01-02T03:04:10.000Z',
      'expires_at': '2026-01-02T03:04:50.000Z',
      'duration_seconds': 0,
      'caller_name': 'Caller',
      'receiver_name': 'Group',
      'participants': ['caller', 'member-1', 'member-2'],
      'accepted_participant_ids': ['member-1'],
      'declined_participant_ids': [],
    });

    expect(call.callId, 'call-1');
    expect(call.isGroupCall, isTrue);
    expect(call.status, CallStatus.accepted);
    expect(call.acceptedAt, DateTime.utc(2026, 1, 2, 3, 4, 10));
    expect(call.acceptedParticipantIds, ['member-1']);
    expect(call.toMap()['receiver_ids'], ['member-1', 'member-2']);
  });
}
