import 'package:livekit_client/livekit_client.dart';
import '../repositories/call_repository.dart';

class LeaveLiveKitRoomUseCase {
  final CallRepository repository;

  LeaveLiveKitRoomUseCase(this.repository);

  Future<void> execute(Room room) {
    return repository.leaveLiveKitRoom(room);
  }
}
