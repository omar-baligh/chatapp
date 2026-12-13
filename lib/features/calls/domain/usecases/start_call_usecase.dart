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
  }) {
    return repository.startCall(
      receiverId: receiverId,
      receiverName: receiverName,
      receiverPhoto: receiverPhoto,
      conversationId: conversationId,
      callType: callType,
    );
  }
}
