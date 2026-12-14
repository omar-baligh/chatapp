import '../entities/call_entity.dart';
import '../entities/call_status.dart';
import '../repositories/call_repository.dart';

class StartCallUseCase {
  final CallRepository repository;

  StartCallUseCase(this.repository);

  Future<CallEntity> execute({
    required String receiverId,
    required String receiverName,
    String? receiverPhoto,
    required String conversationId,
    required CallType callType,
    List<String> receiverIds = const [],
    String? groupId,
  }) {
    return repository.startCall(
      receiverId: receiverId,
      receiverName: receiverName,
      receiverPhoto: receiverPhoto,
      conversationId: conversationId,
      callType: callType,
      receiverIds: receiverIds,
      groupId: groupId,
    );
  }
}
