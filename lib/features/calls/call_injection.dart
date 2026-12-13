import 'package:provider/provider.dart';
import 'package:nested/nested.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'data/repositories/call_repository_impl.dart';
import 'domain/repositories/call_repository.dart';
import 'domain/usecases/accept_call_usecase.dart';
import 'domain/usecases/cancel_call_usecase.dart';
import 'domain/usecases/end_call_usecase.dart';
import 'domain/usecases/get_call_history_usecase.dart';
import 'domain/usecases/get_incoming_calls_usecase.dart';
import 'domain/usecases/join_livekit_room_usecase.dart';
import 'domain/usecases/leave_livekit_room_usecase.dart';
import 'domain/usecases/mark_call_missed_usecase.dart';
import 'domain/usecases/reject_call_usecase.dart';
import 'domain/usecases/request_livekit_credentials_usecase.dart';
import 'domain/usecases/start_call_usecase.dart';
import 'domain/usecases/switch_camera_usecase.dart';
import 'domain/usecases/toggle_camera_usecase.dart';
import 'domain/usecases/toggle_microphone_usecase.dart';
import 'presentation/bloc/call_bloc.dart';

List<SingleChildWidget> buildCallProviders() {
  final CallRepository repository = CallRepositoryImpl();

  return [
    Provider<CallRepository>.value(value: repository),
    Provider<StartCallUseCase>(create: (_) => StartCallUseCase(repository)),
    Provider<GetIncomingCallsUseCase>(
      create: (_) => GetIncomingCallsUseCase(repository),
    ),
    Provider<GetCallHistoryUseCase>(
      create: (_) => GetCallHistoryUseCase(repository),
    ),
    Provider<AcceptCallUseCase>(create: (_) => AcceptCallUseCase(repository)),
    Provider<RejectCallUseCase>(create: (_) => RejectCallUseCase(repository)),
    Provider<CancelCallUseCase>(create: (_) => CancelCallUseCase(repository)),
    Provider<EndCallUseCase>(create: (_) => EndCallUseCase(repository)),
    Provider<MarkCallMissedUseCase>(
      create: (_) => MarkCallMissedUseCase(repository),
    ),
    Provider<JoinLiveKitRoomUseCase>(
      create: (_) => JoinLiveKitRoomUseCase(repository),
    ),
    Provider<RequestLiveKitCredentialsUseCase>(
      create: (_) => RequestLiveKitCredentialsUseCase(repository),
    ),
    Provider<LeaveLiveKitRoomUseCase>(
      create: (_) => LeaveLiveKitRoomUseCase(repository),
    ),
    Provider<ToggleMicrophoneUseCase>(
      create: (_) => ToggleMicrophoneUseCase(repository),
    ),
    Provider<ToggleCameraUseCase>(
      create: (_) => ToggleCameraUseCase(repository),
    ),
    Provider<SwitchCameraUseCase>(
      create: (_) => SwitchCameraUseCase(repository),
    ),
    BlocProvider<CallBloc>(
      create: (context) => CallBloc(
        startCallUseCase: context.read<StartCallUseCase>(),
        getIncomingCallsUseCase: context.read<GetIncomingCallsUseCase>(),
        acceptCallUseCase: context.read<AcceptCallUseCase>(),
        rejectCallUseCase: context.read<RejectCallUseCase>(),
        cancelCallUseCase: context.read<CancelCallUseCase>(),
        endCallUseCase: context.read<EndCallUseCase>(),
        markCallMissedUseCase: context.read<MarkCallMissedUseCase>(),
        joinLiveKitRoomUseCase: context.read<JoinLiveKitRoomUseCase>(),
        requestLiveKitCredentialsUseCase: context
            .read<RequestLiveKitCredentialsUseCase>(),
        leaveLiveKitRoomUseCase: context.read<LeaveLiveKitRoomUseCase>(),
        toggleMicrophoneUseCase: context.read<ToggleMicrophoneUseCase>(),
        toggleCameraUseCase: context.read<ToggleCameraUseCase>(),
        switchCameraUseCase: context.read<SwitchCameraUseCase>(),
      ),
    ),
  ];
}
