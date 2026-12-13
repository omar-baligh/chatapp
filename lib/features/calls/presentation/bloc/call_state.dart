import 'package:livekit_client/livekit_client.dart';
import '../../domain/entities/call_entity.dart';

abstract class CallState {
  const CallState();
}

class CallInitial extends CallState {
  const CallInitial();
}

class CallLoading extends CallState {
  final String? message;
  final CallEntity? call;

  const CallLoading({this.message, this.call});
}

class OutgoingCallRinging extends CallState {
  final CallEntity call;

  const OutgoingCallRinging(this.call);
}

class IncomingCallRinging extends CallState {
  final CallEntity call;

  const IncomingCallRinging(this.call);
}

class CallConnecting extends CallState {
  final CallEntity call;
  final Room? room;

  const CallConnecting(this.call, {this.room});
}

class CallConnected extends CallState {
  final CallEntity call;
  final Room room;
  final int durationSeconds;
  final bool microphoneEnabled;
  final bool cameraEnabled;

  const CallConnected({
    required this.call,
    required this.room,
    this.durationSeconds = 0,
    this.microphoneEnabled = true,
    this.cameraEnabled = true,
  });

  CallConnected copyWith({
    CallEntity? call,
    Room? room,
    int? durationSeconds,
    bool? microphoneEnabled,
    bool? cameraEnabled,
  }) {
    return CallConnected(
      call: call ?? this.call,
      room: room ?? this.room,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      cameraEnabled: cameraEnabled ?? this.cameraEnabled,
      microphoneEnabled: microphoneEnabled ?? this.microphoneEnabled,
    );
  }
}

class CallReconnecting extends CallState {
  final CallEntity call;
  final Room room;

  const CallReconnecting(this.call, this.room);
}

class CallRejected extends CallState {
  final CallEntity call;
  final String? reason;

  const CallRejected(this.call, {this.reason});
}

class CallEnded extends CallState {
  final CallEntity call;
  final String? reason;

  const CallEnded(this.call, {this.reason});
}

class CallMissed extends CallState {
  final CallEntity call;

  const CallMissed(this.call);
}

class CallFailure extends CallState {
  final String message;
  final CallEntity? call;

  const CallFailure(this.message, {this.call});
}
