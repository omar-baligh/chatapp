import 'package:flutter_test/flutter_test.dart';
import 'package:chatapp1/features/calls/domain/entities/call_status.dart';
import 'package:chatapp1/features/calls/domain/entities/call_entity.dart';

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
}
