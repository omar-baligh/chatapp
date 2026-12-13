import '../repositories/call_repository.dart';

class MarkCallMissedUseCase {
  final CallRepository repository;

  MarkCallMissedUseCase(this.repository);

  Future<void> execute(String callId) {
    return repository.markCallMissed(callId);
  }
}
