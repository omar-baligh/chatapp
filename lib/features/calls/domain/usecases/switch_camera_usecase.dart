import 'package:livekit_client/livekit_client.dart';
import '../repositories/call_repository.dart';

class SwitchCameraUseCase {
  final CallRepository repository;

  SwitchCameraUseCase(this.repository);

  Future<void> execute(Room room) {
    return repository.switchCamera(room);
  }
}
