import '../repositories/call_repository.dart';

class RejectCallUseCase {
  final CallRepository repository;

  RejectCallUseCase(this.repository);

  Future<void> execute(String callId) {
    return repository.rejectCall(callId);
  }
}
