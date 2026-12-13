import '../repositories/call_repository.dart';

class RequestLiveKitCredentialsUseCase {
  final CallRepository repository;

  RequestLiveKitCredentialsUseCase(this.repository);

  Future<({String serverUrl, String token, String roomName})> execute({
    required String callId,
    required String roomName,
  }) {
    return repository.requestLiveKitCredentials(
      callId: callId,
      roomName: roomName,
    );
  }
}
