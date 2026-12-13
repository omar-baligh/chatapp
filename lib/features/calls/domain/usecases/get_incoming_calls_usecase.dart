import '../entities/call_entity.dart';
import '../repositories/call_repository.dart';

class GetIncomingCallsUseCase {
  final CallRepository repository;

  GetIncomingCallsUseCase(this.repository);

  Stream<List<CallEntity>> execute(String currentUserId) {
    return repository.getIncomingCalls(currentUserId);
  }

  Stream<CallEntity?> watchCall(String callId) {
    return repository.listenToCallState(callId);
  }
}
