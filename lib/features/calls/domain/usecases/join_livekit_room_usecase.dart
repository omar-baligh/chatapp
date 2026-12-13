import 'package:livekit_client/livekit_client.dart';
import '../repositories/call_repository.dart';

class JoinLiveKitRoomUseCase {
  final CallRepository repository;

  JoinLiveKitRoomUseCase(this.repository);

  Future<Room> execute({required String serverUrl, required String token}) {
    return repository.joinLiveKitRoom(serverUrl: serverUrl, token: token);
  }
}
