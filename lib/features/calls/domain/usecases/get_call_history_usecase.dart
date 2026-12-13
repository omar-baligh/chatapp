import '../entities/call_entity.dart';
import '../repositories/call_repository.dart';

class GetCallHistoryUseCase {
  final CallRepository repository;

  GetCallHistoryUseCase(this.repository);

  Stream<List<CallEntity>> call(String currentUserId) {
    return repository.getCallHistory(currentUserId);
  }
}
