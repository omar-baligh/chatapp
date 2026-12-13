import '../repositories/call_repository.dart';

class CancelCallUseCase {
  final CallRepository repository;

  CancelCallUseCase(this.repository);

  Future<void> execute(String callId) {
    return repository.cancelCall(callId);
  }
}
