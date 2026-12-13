import '../repositories/call_repository.dart';

class AcceptCallUseCase {
  final CallRepository repository;

  AcceptCallUseCase(this.repository);

  Future<void> execute(String callId) {
    return repository.acceptCall(callId);
  }
}
