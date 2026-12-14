import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';
import '../../domain/usecases/accept_call_usecase.dart';
import '../../domain/usecases/cancel_call_usecase.dart';
import '../../domain/usecases/end_call_usecase.dart';
import '../../domain/usecases/get_incoming_calls_usecase.dart';
import '../../domain/usecases/join_livekit_room_usecase.dart';
import '../../domain/usecases/leave_livekit_room_usecase.dart';
import '../../domain/usecases/mark_call_missed_usecase.dart';
import '../../domain/usecases/reject_call_usecase.dart';
import '../../domain/usecases/request_livekit_credentials_usecase.dart';
import '../../domain/usecases/start_call_usecase.dart';
import '../../domain/usecases/switch_camera_usecase.dart';
import '../../domain/usecases/toggle_camera_usecase.dart';
import '../../domain/usecases/toggle_microphone_usecase.dart';
import '../../../../services/call_ringtone_service.dart';
import 'call_event.dart';
import 'call_state.dart';

class CallBloc extends Bloc<CallEvent, CallState> {
  final StartCallUseCase startCallUseCase;
  final GetIncomingCallsUseCase getIncomingCallsUseCase;
  final AcceptCallUseCase acceptCallUseCase;
  final RejectCallUseCase rejectCallUseCase;
  final CancelCallUseCase cancelCallUseCase;
  final EndCallUseCase endCallUseCase;
  final MarkCallMissedUseCase markCallMissedUseCase;
  final JoinLiveKitRoomUseCase joinLiveKitRoomUseCase;
  final RequestLiveKitCredentialsUseCase requestLiveKitCredentialsUseCase;
  final LeaveLiveKitRoomUseCase leaveLiveKitRoomUseCase;
  final ToggleMicrophoneUseCase toggleMicrophoneUseCase;
  final ToggleCameraUseCase toggleCameraUseCase;
  final SwitchCameraUseCase switchCameraUseCase;
  final CallRingtoneService _ringtoneService;

  StreamSubscription<List<CallEntity>>? _incomingSubscription;
  StreamSubscription<CallEntity?>? _activeCallSubscription;
  EventsListener<RoomEvent>? _roomListener;
  Timer? _durationTimer;
  Timer? _ringingTimer;
  Room? _room;
  CallEntity? _activeCall;
  String? _currentUserId;

  CallBloc({
    required this.startCallUseCase,
    required this.getIncomingCallsUseCase,
    required this.acceptCallUseCase,
    required this.rejectCallUseCase,
    required this.cancelCallUseCase,
    required this.endCallUseCase,
    required this.markCallMissedUseCase,
    required this.joinLiveKitRoomUseCase,
    required this.requestLiveKitCredentialsUseCase,
    required this.leaveLiveKitRoomUseCase,
    required this.toggleMicrophoneUseCase,
    required this.toggleCameraUseCase,
    required this.switchCameraUseCase,
    CallRingtoneService? ringtoneService,
  }) : _ringtoneService = ringtoneService ?? CallRingtoneService(),
       super(const CallInitial()) {
    unawaited(
      _ringtoneService.prepareForWeb().catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        addError(error, stackTrace);
      }),
    );
    on<StartAudioCall>(_onStartAudioCall);
    on<StartVideoCall>(_onStartVideoCall);
    on<ListenIncomingCalls>(_onListenIncomingCalls);
    on<IncomingCallReceived>(_onIncomingCallReceived);
    on<IncomingCallStreamFailed>(_onIncomingCallStreamFailed);
    on<CallStateUpdated>(_onCallStateUpdated);
    on<AcceptCall>(_onAcceptCall);
    on<RejectCall>(_onRejectCall);
    on<CancelCall>(_onCancelCall);
    on<EndCall>(_onEndCall);
    on<JoinCallRoom>(_onJoinCallRoom);
    on<LeaveCallRoom>(_onLeaveCallRoom);
    on<ToggleMicrophone>(_onToggleMicrophone);
    on<ToggleCamera>(_onToggleCamera);
    on<SwitchCamera>(_onSwitchCamera);
    on<ParticipantConnected>(_onParticipantConnected);
    on<ParticipantDisconnected>(_onParticipantDisconnected);
    on<ConnectionStateChanged>(_onConnectionStateChanged);
    on<CallTimeoutExpired>(_onCallTimeoutExpired);
    on<CallDurationTick>(_onCallDurationTick);
  }

  void unlockRingtoneFromUserGesture() {
    unawaited(
      _ringtoneService.unlockForWeb().catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        addError(error, stackTrace);
      }),
    );
  }

  Future<void> _onStartAudioCall(
    StartAudioCall event,
    Emitter<CallState> emit,
  ) async {
    await _startCall(
      receiverId: event.receiverId,
      receiverName: event.receiverName,
      receiverPhoto: event.receiverPhoto,
      conversationId: event.conversationId,
      receiverIds: event.receiverIds,
      groupId: event.groupId,
      callType: CallType.audio,
      emit: emit,
    );
  }

  Future<void> _onStartVideoCall(
    StartVideoCall event,
    Emitter<CallState> emit,
  ) async {
    await _startCall(
      receiverId: event.receiverId,
      receiverName: event.receiverName,
      receiverPhoto: event.receiverPhoto,
      conversationId: event.conversationId,
      receiverIds: event.receiverIds,
      groupId: event.groupId,
      callType: CallType.video,
      emit: emit,
    );
  }

  Future<void> _startCall({
    required String receiverId,
    required String receiverName,
    required String? receiverPhoto,
    required String conversationId,
    required List<String> receiverIds,
    required String? groupId,
    required CallType callType,
    required Emitter<CallState> emit,
  }) async {
    if (_activeCall != null) {
      emit(const CallFailure('A call is already active.'));
      return;
    }

    emit(const CallLoading(message: 'Creating call...'));
    try {
      final call = await startCallUseCase.execute(
        receiverId: receiverId,
        receiverName: receiverName,
        receiverPhoto: receiverPhoto,
        conversationId: conversationId,
        callType: callType,
        receiverIds: receiverIds,
        groupId: groupId,
      );
      _activeCall = call;
      emit(OutgoingCallRinging(call));
      _startRingingTimer(call);
      _watchActiveCall(call.callId);
      _startRingtone();
    } catch (error) {
      emit(CallFailure(_friendlyError(error)));
    }
  }

  void _onListenIncomingCalls(
    ListenIncomingCalls event,
    Emitter<CallState> emit,
  ) {
    _currentUserId = event.currentUserId;
    _incomingSubscription?.cancel();
    try {
      _incomingSubscription = getIncomingCallsUseCase
          .execute(event.currentUserId)
          .listen(
            (calls) {
              if (isClosed) return;
              final activeIncoming = calls.where((call) {
                if (!call.receiverIds.contains(event.currentUserId) ||
                    call.declinedParticipantIds.contains(event.currentUserId) ||
                    (!call.isGroupCall && call.status == CallStatus.accepted) ||
                    call.acceptedParticipantIds.contains(event.currentUserId)) {
                  return false;
                }
                final expiresAt = call.expiresAt;
                return call.status != CallStatus.ringing ||
                    expiresAt == null ||
                    expiresAt.isAfter(DateTime.now());
              }).toList();

              if (activeIncoming.isEmpty) return;
              activeIncoming.sort((a, b) => b.createdAt.compareTo(a.createdAt));
              add(IncomingCallReceived(activeIncoming.first));
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!isClosed) {
                add(IncomingCallStreamFailed(_friendlyError(error)));
              }
            },
          );
    } catch (error) {
      emit(CallFailure(_friendlyError(error)));
    }
  }

  void _onIncomingCallStreamFailed(
    IncomingCallStreamFailed event,
    Emitter<CallState> emit,
  ) {
    emit(CallFailure(event.message));
  }

  void _onIncomingCallReceived(
    IncomingCallReceived event,
    Emitter<CallState> emit,
  ) {
    if (_activeCall?.callId == event.call.callId &&
        state is IncomingCallRinging) {
      return;
    }
    if (_activeCall != null && _activeCall!.callId != event.call.callId) {
      return;
    }
    _activeCall = event.call;
    emit(IncomingCallRinging(event.call));
    if (event.call.status == CallStatus.ringing) {
      _startRingingTimer(event.call);
    }
    _watchActiveCall(event.call.callId);
    _startRingtone();
  }

  void _onCallStateUpdated(CallStateUpdated event, Emitter<CallState> emit) {
    final call = event.call;
    _activeCall = call;

    switch (call.status) {
      case CallStatus.accepted:
        _ringingTimer?.cancel();
        _ringingTimer = null;
        if (call.isGroupCall &&
            call.callerId != _currentUserId &&
            !call.acceptedParticipantIds.contains(_currentUserId)) {
          break;
        }
        _stopRingtone();
        if (state is! CallConnected && state is! CallConnecting) {
          emit(CallConnecting(call));
        }
        break;
      case CallStatus.rejected:
        _stopRingtone();
        emit(CallRejected(call));
        _cleanupLocalCall();
        break;
      case CallStatus.cancelled:
        _stopRingtone();
        emit(CallEnded(call, reason: 'Call cancelled'));
        unawaited(_cleanupRoom());
        break;
      case CallStatus.missed:
        _stopRingtone();
        emit(CallMissed(call));
        _cleanupLocalCall();
        break;
      case CallStatus.ended:
        _stopRingtone();
        emit(CallEnded(call));
        unawaited(_cleanupRoom());
        break;
      case CallStatus.ringing:
        break;
    }
  }

  Future<void> _onAcceptCall(AcceptCall event, Emitter<CallState> emit) async {
    if (_activeCall == null || _activeCall!.callId != event.callId) return;
    _stopRingtone();
    emit(CallLoading(message: 'Accepting call...', call: _activeCall));
    try {
      await acceptCallUseCase.execute(event.callId);
      _ringingTimer?.cancel();
      _activeCall = _activeCall!.copyWith(
        status: CallStatus.accepted,
        acceptedAt: DateTime.now(),
        acceptedParticipantIds: {
          ..._activeCall!.acceptedParticipantIds,
          ?_currentUserId,
        }.toList(),
      );
      emit(CallConnecting(_activeCall!));
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  Future<void> _onRejectCall(RejectCall event, Emitter<CallState> emit) async {
    if (_activeCall == null || _activeCall!.callId != event.callId) return;
    _stopRingtone();
    try {
      await rejectCallUseCase.execute(event.callId);
      emit(CallRejected(_activeCall!, reason: 'Call rejected'));
      _cleanupLocalCall();
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  Future<void> _onCancelCall(CancelCall event, Emitter<CallState> emit) async {
    if (_activeCall == null || _activeCall!.callId != event.callId) return;
    _stopRingtone();
    try {
      await cancelCallUseCase.execute(event.callId);
      emit(CallEnded(_activeCall!, reason: 'Call cancelled'));
      unawaited(_cleanupRoom());
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  Future<void> _onEndCall(EndCall event, Emitter<CallState> emit) async {
    if (_activeCall == null || _activeCall!.callId != event.callId) return;

    final duration = state is CallConnected
        ? (state as CallConnected).durationSeconds
        : null;
    if (_activeCall!.isGroupCall && _activeCall!.callerId != _currentUserId) {
      emit(CallEnded(_activeCall!, reason: 'Left group call'));
      await _cleanupRoom();
      return;
    }
    _stopRingtone();
    try {
      await endCallUseCase.execute(event.callId, durationSeconds: duration);
      emit(CallEnded(_activeCall!, reason: 'Call ended'));
      unawaited(_cleanupRoom());
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  Future<void> _onJoinCallRoom(
    JoinCallRoom event,
    Emitter<CallState> emit,
  ) async {
    if (_room != null) return;
    _stopRingtone();
    emit(CallConnecting(event.call));
    Room? joinedRoom;
    try {
      final credentials = await requestLiveKitCredentialsUseCase.execute(
        callId: event.call.callId,
        roomName: event.call.roomName,
      );
      final room = await joinLiveKitRoomUseCase.execute(
        serverUrl: credentials.serverUrl,
        token: credentials.token,
      );
      joinedRoom = room;
      _room = room;
      _activeCall = event.call;
      _observeRoom(room);

      if (event.call.callType == CallType.video) {
        await room.localParticipant?.setCameraEnabled(true);
      }
      await room.localParticipant?.setMicrophoneEnabled(true);

      emit(
        CallConnected(
          call: event.call,
          room: room,
          microphoneEnabled:
              room.localParticipant?.isMicrophoneEnabled() ?? true,
          cameraEnabled:
              event.call.callType == CallType.video &&
              (room.localParticipant?.isCameraEnabled() ?? false),
        ),
      );
      _startDurationTimer();
    } catch (error) {
      if (joinedRoom != null) {
        await _roomListener?.dispose();
        _roomListener = null;
        try {
          await leaveLiveKitRoomUseCase.execute(joinedRoom);
        } catch (cleanupError, stackTrace) {
          addError(cleanupError, stackTrace);
        }
        _room = null;
      }
      emit(CallFailure(_friendlyError(error), call: event.call));
    }
  }

  Future<void> _onLeaveCallRoom(
    LeaveCallRoom event,
    Emitter<CallState> emit,
  ) async {
    await _cleanupRoom();
    if (_activeCall != null) {
      emit(CallEnded(_activeCall!, reason: 'Call left'));
    } else {
      emit(const CallInitial());
    }
  }

  Future<void> _onToggleMicrophone(
    ToggleMicrophone event,
    Emitter<CallState> emit,
  ) async {
    final room = _room;
    if (room == null) return;
    try {
      final enabled = await toggleMicrophoneUseCase.execute(room);
      if (state is CallConnected) {
        emit((state as CallConnected).copyWith(microphoneEnabled: enabled));
      }
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  Future<void> _onToggleCamera(
    ToggleCamera event,
    Emitter<CallState> emit,
  ) async {
    final room = _room;
    if (room == null) return;
    try {
      final enabled = await toggleCameraUseCase.execute(room);
      if (state is CallConnected) {
        emit((state as CallConnected).copyWith(cameraEnabled: enabled));
      }
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  Future<void> _onSwitchCamera(
    SwitchCamera event,
    Emitter<CallState> emit,
  ) async {
    final room = _room;
    if (room == null) return;
    try {
      await switchCameraUseCase.execute(room);
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  void _onParticipantConnected(
    ParticipantConnected event,
    Emitter<CallState> emit,
  ) {
    if (state is CallConnected && _activeCall != null) {
      emit((state as CallConnected).copyWith());
    }
  }

  void _onParticipantDisconnected(
    ParticipantDisconnected event,
    Emitter<CallState> emit,
  ) {
    if (_activeCall == null) return;
    if (_activeCall!.isGroupCall) {
      if (state is CallConnected) {
        emit((state as CallConnected).copyWith());
      }
      return;
    }
    final callId = _activeCall!.callId;
    emit(CallEnded(_activeCall!, reason: 'Remote participant disconnected'));
    unawaited(_markCallEndedWithoutBlocking(callId));
    unawaited(_cleanupRoom());
  }

  void _onConnectionStateChanged(
    ConnectionStateChanged event,
    Emitter<CallState> emit,
  ) {
    if (_activeCall == null) return;
    switch (event.connectionState) {
      case ConnectionState.reconnecting:
        if (_room != null) {
          emit(CallReconnecting(_activeCall!, _room!));
        }
        break;
      case ConnectionState.connected:
        if (_room != null && state is CallReconnecting) {
          emit(CallConnected(call: _activeCall!, room: _room!));
        }
        break;
      case ConnectionState.disconnected:
        emit(CallEnded(_activeCall!, reason: 'Call disconnected'));
        if (!_activeCall!.isGroupCall ||
            _activeCall!.callerId == _currentUserId) {
          unawaited(_markCallEndedWithoutBlocking(_activeCall!.callId));
        }
        unawaited(_cleanupRoom());
        break;
      case ConnectionState.connecting:
        emit(CallConnecting(_activeCall!, room: _room));
        break;
    }
  }

  Future<void> _onCallTimeoutExpired(
    CallTimeoutExpired event,
    Emitter<CallState> emit,
  ) async {
    if (_activeCall == null ||
        _activeCall!.callId != event.callId ||
        _activeCall!.status != CallStatus.ringing) {
      return;
    }
    try {
      await markCallMissedUseCase.execute(event.callId);
      emit(CallMissed(_activeCall!));
      _cleanupLocalCall();
    } catch (error) {
      emit(CallFailure(_friendlyError(error), call: _activeCall));
    }
  }

  void _onCallDurationTick(CallDurationTick event, Emitter<CallState> emit) {
    if (state is CallConnected) {
      final connected = state as CallConnected;
      emit(connected.copyWith(durationSeconds: connected.durationSeconds + 1));
    }
  }

  void _watchActiveCall(String callId) {
    _activeCallSubscription?.cancel();
    _activeCallSubscription = getIncomingCallsUseCase.watchCall(callId).listen((
      call,
    ) {
      if (call != null && !isClosed) add(CallStateUpdated(call));
    });
  }

  void _observeRoom(Room room) {
    _roomListener?.dispose();
    _roomListener = room.createListener();
    _roomListener!
      ..on<RoomReconnectingEvent>((_) {
        if (!isClosed) {
          add(const ConnectionStateChanged(ConnectionState.reconnecting));
        }
      })
      ..on<RoomResumingEvent>((_) {
        if (!isClosed) {
          add(const ConnectionStateChanged(ConnectionState.reconnecting));
        }
      })
      ..on<RoomReconnectedEvent>((_) {
        if (!isClosed) {
          add(const ConnectionStateChanged(ConnectionState.connected));
        }
      })
      ..on<RoomDisconnectedEvent>((_) {
        if (!isClosed) {
          add(const ConnectionStateChanged(ConnectionState.disconnected));
        }
      })
      ..on<ParticipantConnectedEvent>((event) {
        if (!isClosed) add(ParticipantConnected(event.participant));
      })
      ..on<ParticipantDisconnectedEvent>((event) {
        if (!isClosed) add(ParticipantDisconnected(event.participant));
      });
  }

  void _startRingingTimer(CallEntity call) {
    _ringingTimer?.cancel();
    final remaining =
        call.expiresAt?.difference(DateTime.now()) ??
        const Duration(seconds: 45);
    final safeRemaining = remaining.isNegative ? Duration.zero : remaining;
    _ringingTimer = Timer(safeRemaining, () {
      if (!isClosed) add(CallTimeoutExpired(call.callId));
    });
  }

  void _startRingtone() {
    unawaited(
      _ringtoneService.start().catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        addError(error, stackTrace);
      }),
    );
  }

  void _stopRingtone() {
    unawaited(
      _ringtoneService.stop().catchError((Object error, StackTrace stackTrace) {
        addError(error, stackTrace);
      }),
    );
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isClosed) return;
      add(const CallDurationTick());
    });
  }

  Future<void> _cleanupRoom() async {
    _durationTimer?.cancel();
    _durationTimer = null;
    await _roomListener?.dispose();
    _roomListener = null;
    if (_room != null) {
      await leaveLiveKitRoomUseCase.execute(_room!);
      _room = null;
    }
    _cleanupLocalCall();
  }

  Future<void> _markCallEndedWithoutBlocking(String callId) async {
    try {
      await endCallUseCase.execute(callId);
    } catch (error, stackTrace) {
      addError(error, stackTrace);
    }
  }

  void _cleanupLocalCall() {
    _stopRingtone();
    _ringingTimer?.cancel();
    _ringingTimer = null;
    _activeCallSubscription?.cancel();
    _activeCallSubscription = null;
    _activeCall = null;
  }

  String _friendlyError(Object error) {
    return error
        .toString()
        .replaceFirst(RegExp(r'^Exception:\\s*'), '')
        .replaceFirst(RegExp(r'^FirebaseException:\\s*'), '');
  }

  @override
  Future<void> close() async {
    await _incomingSubscription?.cancel();
    await _activeCallSubscription?.cancel();
    await _roomListener?.dispose();
    _durationTimer?.cancel();
    _ringingTimer?.cancel();
    if (_room != null) {
      await leaveLiveKitRoomUseCase.execute(_room!);
    }
    await _ringtoneService.dispose();
    return super.close();
  }
}
