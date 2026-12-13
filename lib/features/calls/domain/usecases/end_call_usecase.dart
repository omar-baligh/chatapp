import '../repositories/call_repository.dart';

class EndCallUseCase {
  final CallRepository repository;

  EndCallUseCase(this.repository);

  Future<void> execute(String callId, {int? durationSeconds}) {
    return repository.endCall(callId, durationSeconds: durationSeconds);
  }
}
