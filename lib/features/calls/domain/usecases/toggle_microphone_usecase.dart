import 'package:livekit_client/livekit_client.dart';
import '../repositories/call_repository.dart';

class ToggleMicrophoneUseCase {
  final CallRepository repository;

  ToggleMicrophoneUseCase(this.repository);

  Future<bool> execute(Room room, {bool? enabled}) {
    return repository.toggleMicrophone(room, enabled: enabled);
  }
}
