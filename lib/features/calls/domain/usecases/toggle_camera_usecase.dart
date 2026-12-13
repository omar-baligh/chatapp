import 'package:livekit_client/livekit_client.dart';
import '../repositories/call_repository.dart';

class ToggleCameraUseCase {
  final CallRepository repository;

  ToggleCameraUseCase(this.repository);

  Future<bool> execute(Room room, {bool? enabled}) {
    return repository.toggleCamera(room, enabled: enabled);
  }
}
