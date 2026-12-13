import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../domain/entities/call_status.dart';
import '../models/call_model.dart';

abstract class CallRemoteDataSource {
  Future<CallModel> createCallRecord(CallModel callModel);
  Future<void> acceptCall(String callId);
  Future<void> rejectCall(String callId);
  Future<void> cancelCall(String callId);
  Future<void> endCall(String callId, {int? durationSeconds});
  Future<void> markCallMissed(String callId);
  Stream<List<CallModel>> listenToIncomingCalls(String currentUserId);
  Stream<List<CallModel>> getCallHistory(String currentUserId);
  Stream<CallModel?> listenToCallState(String callId);
  Future<CallModel?> getCallRecord(String callId);
  Future<({String serverUrl, String token, String roomName})>
  requestLiveKitCredentials({required String callId, required String roomName});
}

class CallRemoteDataSourceImpl implements CallRemoteDataSource {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CallRemoteDataSourceImpl({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance;

  @override
  Future<({String serverUrl, String token, String roomName})>
  requestLiveKitCredentials({
    required String callId,
    required String roomName,
  }) async {
    final callable = _functions.httpsCallable('generateLiveKitToken');
    final result = await callable.call<Map<String, dynamic>>({
      'callId': callId,
      'roomName': roomName,
    });
    final data = Map<String, dynamic>.from(result.data);
    final serverUrl = data['serverUrl'] as String?;
    final token = data['token'] as String?;
    final returnedRoomName = data['roomName'] as String?;
    if (serverUrl == null ||
        serverUrl.isEmpty ||
        token == null ||
        token.isEmpty ||
        returnedRoomName != roomName) {
      throw Exception('Invalid LiveKit credentials returned by the server.');
    }
    return (serverUrl: serverUrl, token: token, roomName: roomName);
  }

  @override
  Future<CallModel> createCallRecord(CallModel callModel) async {
    final docRef = callModel.callId.isEmpty
        ? _firestore.collection('calls').doc()
        : _firestore.collection('calls').doc(callModel.callId);
    final data = callModel.toMap();
    data['roomName'] = 'call_${docRef.id}';
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();

    await docRef.set(data);
    final snapshot = await docRef.get();
    return CallModel.fromFirestore(snapshot);
  }

  @override
  Future<void> acceptCall(String callId) async {
    final docRef = _firestore.collection('calls').doc(callId);

    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception('Call record not found.');
      }

      final data = snapshot.data();
      final currentStatus = data?['status'] as String?;

      if (currentStatus != 'ringing') {
        throw Exception(
          'Call cannot be accepted because it is no longer ringing.',
        );
      }

      transaction.update(docRef, {
        'status': CallStatus.accepted.toShortString(),
        'acceptedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> rejectCall(String callId) async {
    final docRef = _firestore.collection('calls').doc(callId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception('Call record not found.');
      if (snapshot.data()?['status'] != 'ringing') {
        throw Exception('Call is no longer ringing.');
      }
      transaction.update(docRef, {
        'status': CallStatus.rejected.toShortString(),
        'endedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> cancelCall(String callId) async {
    final docRef = _firestore.collection('calls').doc(callId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception('Call record not found.');
      if (snapshot.data()?['status'] != 'ringing') {
        throw Exception('Call can no longer be cancelled.');
      }
      transaction.update(docRef, {
        'status': CallStatus.cancelled.toShortString(),
        'endedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> endCall(String callId, {int? durationSeconds}) async {
    final docRef = _firestore.collection('calls').doc(callId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception('Call record not found.');
      final status = snapshot.data()?['status'] as String?;
      if (status == 'ended' ||
          status == 'rejected' ||
          status == 'cancelled' ||
          status == 'missed') {
        return;
      }
      final Map<String, dynamic> updateData = {
        'status': CallStatus.ended.toShortString(),
        'endedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (durationSeconds != null && durationSeconds >= 0) {
        updateData['durationSeconds'] = durationSeconds;
      }
      transaction.update(docRef, updateData);
    });
  }

  @override
  Future<void> markCallMissed(String callId) async {
    final docRef = _firestore.collection('calls').doc(callId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;
      if (snapshot.data()?['status'] != 'ringing') return;
      transaction.update(docRef, {
        'status': CallStatus.missed.toShortString(),
        'endedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<List<CallModel>> listenToIncomingCalls(String currentUserId) {
    return _firestore
        .collection('calls')
        .where('receiverId', isEqualTo: currentUserId)
        .where('status', isEqualTo: CallStatus.ringing.toShortString())
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => CallModel.fromFirestore(doc)).toList(),
        );
  }

  @override
  Stream<List<CallModel>> getCallHistory(String currentUserId) {
    return _firestore
        .collection('calls')
        .where('participants', arrayContains: currentUserId)
        .snapshots()
        .map((snapshot) {
      final list =
          snapshot.docs.map((doc) => CallModel.fromFirestore(doc)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  @override
  Stream<CallModel?> listenToCallState(String callId) {
    return _firestore
        .collection('calls')
        .doc(callId)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.exists ? CallModel.fromFirestore(snapshot) : null,
        );
  }

  @override
  Future<CallModel?> getCallRecord(String callId) async {
    final snapshot = await _firestore.collection('calls').doc(callId).get();
    return snapshot.exists ? CallModel.fromFirestore(snapshot) : null;
  }
}
