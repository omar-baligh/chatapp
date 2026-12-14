import 'package:livekit_client/livekit_client.dart';
import '../../domain/entities/call_entity.dart';

abstract class CallEvent {
  const CallEvent();
}

class StartAudioCall extends CallEvent {
  final String receiverId;
  final String receiverName;
  final String? receiverPhoto;
  final String conversationId;
  final List<String> receiverIds;
  final String? groupId;

  const StartAudioCall({
    required this.receiverId,
    required this.receiverName,
    this.receiverPhoto,
    required this.conversationId,
    this.receiverIds = const [],
    this.groupId,
  });
}

class StartVideoCall extends CallEvent {
  final String receiverId;
  final String receiverName;
  final String? receiverPhoto;
  final String conversationId;
  final List<String> receiverIds;
  final String? groupId;

  const StartVideoCall({
    required this.receiverId,
    required this.receiverName,
    this.receiverPhoto,
    required this.conversationId,
    this.receiverIds = const [],
    this.groupId,
  });
}

class ListenIncomingCalls extends CallEvent {
  final String currentUserId;

  const ListenIncomingCalls(this.currentUserId);
}

class IncomingCallReceived extends CallEvent {
  final CallEntity call;

  const IncomingCallReceived(this.call);
}

class IncomingCallStreamFailed extends CallEvent {
  final String message;

  const IncomingCallStreamFailed(this.message);
}

class CallStateUpdated extends CallEvent {
  final CallEntity call;

  const CallStateUpdated(this.call);
}

class AcceptCall extends CallEvent {
  final String callId;

  const AcceptCall(this.callId);
}

class RejectCall extends CallEvent {
  final String callId;

  const RejectCall(this.callId);
}

class CancelCall extends CallEvent {
  final String callId;

  const CancelCall(this.callId);
}

class EndCall extends CallEvent {
  final String callId;

  const EndCall(this.callId);
}

class JoinCallRoom extends CallEvent {
  final CallEntity call;

  const JoinCallRoom({required this.call});
}

class LeaveCallRoom extends CallEvent {
  const LeaveCallRoom();
}

class ToggleMicrophone extends CallEvent {
  const ToggleMicrophone();
}

class ToggleCamera extends CallEvent {
  const ToggleCamera();
}

class SwitchCamera extends CallEvent {
  const SwitchCamera();
}

class ParticipantConnected extends CallEvent {
  final RemoteParticipant participant;

  const ParticipantConnected(this.participant);
}

class ParticipantDisconnected extends CallEvent {
  final RemoteParticipant participant;

  const ParticipantDisconnected(this.participant);
}

class ConnectionStateChanged extends CallEvent {
  final ConnectionState connectionState;

  const ConnectionStateChanged(this.connectionState);
}

class CallTimeoutExpired extends CallEvent {
  final String callId;

  const CallTimeoutExpired(this.callId);
}

class CallDurationTick extends CallEvent {
  const CallDurationTick();
}
