import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/message.dart';
import 'supabase_service.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get currentUserId => _auth.currentUser?.uid;

  // Stream of all users (for fallback / global search)
  Stream<List<Map<String, dynamic>>> getUsersStream() {
    return _firestore.collection("Users").snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final user = Map<String, dynamic>.from(doc.data());
        user['uid'] ??= doc.id;
        return user;
      }).toList();
    });
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> getUserPresenceStream(
    String userId,
  ) {
    return _firestore.collection("Users").doc(userId).snapshots();
  }

  Stream<List<Map<String, dynamic>>> getGroupChatsStream() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return _auth.authStateChanges().asyncExpand((user) {
        if (user == null) return Stream.value([]);
        return _groupChatsStreamForUser(user.uid);
      });
    }
    return _groupChatsStreamForUser(uid);
  }

  Stream<List<Map<String, dynamic>>> _groupChatsStreamForUser(String uid) {
    return _firestore
        .collection("chat_rooms")
        .where("participants", arrayContains: uid)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .where((doc) => doc.data()['type'] == 'group')
              .map((doc) => {...doc.data(), 'id': doc.id})
              .toList();
        });
  }

  Future<String> createGroupChat({
    required String name,
    required List<String> participantIds,
  }) async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception("No user logged in.");
    }

    final String groupName = name.trim();
    if (groupName.isEmpty) {
      throw Exception("Please enter a group name.");
    }

    final List<String> participants = {
      ...participantIds.where((id) => id.isNotEmpty),
      currentUser.uid,
    }.toList();

    if (participants.length < 2) {
      throw Exception("Select at least one other user for the group.");
    }

    final DocumentReference<Map<String, dynamic>> groupRef = _firestore
        .collection("chat_rooms")
        .doc();
    await groupRef.set({
      'type': 'group',
      'groupName': groupName,
      'participants': participants,
      'createdBy': currentUser.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return groupRef.id;
  }

  Future<Map<String, dynamic>?> getGroupChat(String chatRoomId) async {
    final DocumentSnapshot<Map<String, dynamic>> groupDoc = await _firestore
        .collection("chat_rooms")
        .doc(chatRoomId)
        .get();
    final Map<String, dynamic>? data = groupDoc.data();
    if (!groupDoc.exists || data?['type'] != 'group') {
      return null;
    }
    return data;
  }

  Future<void> addGroupMembers(
    String chatRoomId,
    List<String> memberIds,
  ) async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception("No user logged in.");
    }

    final List<String> requestedIds = memberIds
        .where((id) => id.isNotEmpty && id != currentUser.uid)
        .toSet()
        .toList();
    if (requestedIds.isEmpty) {
      throw Exception("Select at least one user to add.");
    }

    final DocumentReference<Map<String, dynamic>> groupRef = _firestore
        .collection("chat_rooms")
        .doc(chatRoomId);
    await _firestore.runTransaction((transaction) async {
      final DocumentSnapshot<Map<String, dynamic>> groupDoc = await transaction
          .get(groupRef);
      final Map<String, dynamic>? groupData = groupDoc.data();

      if (!groupDoc.exists || groupData?['type'] != 'group') {
        throw Exception("Group chat not found.");
      }

      final List<String> participants = List<String>.from(
        groupData?['participants'] ?? const [],
      );
      if (!participants.contains(currentUser.uid)) {
        throw Exception("You must be a group member to add users.");
      }

      final List<String> newMemberIds = requestedIds
          .where((id) => !participants.contains(id))
          .toList();
      if (newMemberIds.isEmpty) {
        return;
      }

      for (final String memberId in newMemberIds) {
        final DocumentSnapshot<Map<String, dynamic>> memberDoc =
            await transaction.get(_firestore.collection("Users").doc(memberId));
        if (!memberDoc.exists) {
          throw Exception("One or more selected users could not be found.");
        }
      }

      transaction.update(groupRef, {
        'participants': FieldValue.arrayUnion(newMemberIds),
      });
    });
  }

  // Stream of user's added friends from Users/{uid}/friends subcollection
  Stream<List<Map<String, dynamic>>> getFriendsStream() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return _auth.authStateChanges().asyncExpand((user) {
        if (user == null) return Stream.value([]);
        return _friendsStreamForUser(user.uid);
      });
    }
    return _friendsStreamForUser(uid);
  }

  Stream<List<Map<String, dynamic>>> _friendsStreamForUser(String uid) {
    return _firestore
        .collection("Users")
        .doc(uid)
        .collection("friends")
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final friend = Map<String, dynamic>.from(doc.data());
            return friend;
          }).toList();
        });
  }

  // Send friend request by display name OR email (saves to Firebase)
  Future<void> sendFriendRequest(String identifier) async {
    final String queryText = identifier.trim();
    final User? currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw Exception("No user logged in.");
    }

    if (queryText.isEmpty) {
      throw Exception("Please enter a name or email address.");
    }

    final QuerySnapshot query = await _firestore.collection("Users").get();

    final allUsers = query.docs
        .map((doc) {
          final data = Map<String, dynamic>.from(doc.data() as Map);
          data['uid'] ??= doc.id;
          return data;
        })
        .where((u) => u['uid'] != currentUser.uid)
        .toList();

    final String qLower = queryText.toLowerCase();

    // 1. Try exact email match
    var matches = allUsers.where((u) {
      final email = (u['email'] as String?)?.trim().toLowerCase() ?? "";
      return email == qLower;
    }).toList();

    // 2. Try exact display name match
    if (matches.isEmpty) {
      matches = allUsers.where((u) {
        final name = (u['displayName'] as String?)?.trim().toLowerCase() ?? "";
        return name == qLower;
      }).toList();
    }

    // 3. Try partial name or email match
    if (matches.isEmpty) {
      matches = allUsers.where((u) {
        final name = (u['displayName'] as String?)?.trim().toLowerCase() ?? "";
        final email = (u['email'] as String?)?.trim().toLowerCase() ?? "";
        return name.contains(qLower) || email.contains(qLower);
      }).toList();
    }

    if (matches.isEmpty) {
      throw Exception("No user found matching '$queryText'.");
    }

    final Map<String, dynamic> friendData = matches.first;
    final String targetUID = friendData['uid'] as String;
    final String targetEmail = (friendData['email'] as String?) ?? "";
    final String targetName =
        (friendData['displayName'] as String?)?.trim().isNotEmpty == true
        ? friendData['displayName'] as String
        : (targetEmail.contains('@') ? targetEmail.split('@').first : "User");

    // Check if already friends
    final friendDoc = await _firestore
        .collection("Users")
        .doc(currentUser.uid)
        .collection("friends")
        .doc(targetUID)
        .get();
    if (friendDoc.exists) {
      throw Exception("$targetName is already in your friends list.");
    }

    // Check if request already pending
    final existingRequests = await _firestore
        .collection("friend_requests")
        .where("senderId", isEqualTo: currentUser.uid)
        .get();

    final hasPendingRequest = existingRequests.docs.any((request) {
      final data = request.data();
      return data['receiverId'] == targetUID && data['status'] == 'pending';
    });
    if (hasPendingRequest) {
      throw Exception("Friend request already sent to $targetName.");
    }

    final String currentUserEmail = currentUser.email ?? "";
    final String currentUserName =
        currentUser.displayName?.trim().isNotEmpty == true
        ? currentUser.displayName!.trim()
        : currentUserEmail.split('@').first;

    // Create Friend Request document in Firestore
    await _firestore.collection("friend_requests").add({
      'senderId': currentUser.uid,
      'senderName': currentUserName,
      'senderEmail': currentUserEmail,
      'receiverId': targetUID,
      'receiverName': targetName,
      'receiverEmail': targetEmail,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Stream of pending incoming friend requests for the current user
  Stream<List<Map<String, dynamic>>> getIncomingFriendRequestsStream() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return _auth.authStateChanges().asyncExpand((user) {
        if (user == null) return Stream.value([]);
        return _friendRequestsStreamForUser(user.uid, isIncoming: true);
      });
    }

    return _friendRequestsStreamForUser(uid, isIncoming: true);
  }

  Stream<List<Map<String, dynamic>>> getOutgoingFriendRequestsStream() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return _auth.authStateChanges().asyncExpand((user) {
        if (user == null) return Stream.value([]);
        return _friendRequestsStreamForUser(user.uid, isIncoming: false);
      });
    }

    return _friendRequestsStreamForUser(uid, isIncoming: false);
  }

  Stream<List<Map<String, dynamic>>> _friendRequestsStreamForUser(
    String uid, {
    required bool isIncoming,
  }) {
    return _firestore
        .collection("friend_requests")
        .where(isIncoming ? "receiverId" : "senderId", isEqualTo: uid)
        .where("status", isEqualTo: "pending")
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final req = Map<String, dynamic>.from(doc.data());
            req['id'] = doc.id;
            return req;
          }).toList();
        });
  }

  // Accept a friend request
  Future<void> acceptFriendRequest(Map<String, dynamic> requestData) async {
    final String requestId = requestData['id'] as String;
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception("No user logged in.");
    }

    final requestRef = _firestore.collection("friend_requests").doc(requestId);
    await _firestore.runTransaction((transaction) async {
      final requestSnapshot = await transaction.get(requestRef);
      final request = requestSnapshot.data();
      if (!requestSnapshot.exists || request == null) {
        throw Exception("Friend request no longer exists.");
      }

      final senderId = request['senderId'] as String? ?? '';
      final receiverId = request['receiverId'] as String? ?? '';
      if (receiverId != currentUser.uid ||
          senderId.isEmpty ||
          senderId == currentUser.uid ||
          request['status'] != 'pending') {
        throw Exception("This friend request can no longer be accepted.");
      }

      final receiverRef = _firestore
          .collection("Users")
          .doc(receiverId)
          .collection("friends")
          .doc(senderId);
      final senderRef = _firestore
          .collection("Users")
          .doc(senderId)
          .collection("friends")
          .doc(receiverId);
      final senderName = request['senderName'] as String? ?? "User";
      final senderEmail = request['senderEmail'] as String? ?? "";
      final receiverName = request['receiverName'] as String? ?? "User";
      final receiverEmail = request['receiverEmail'] as String? ?? "";

      transaction.update(requestRef, {'status': 'accepted'});
      transaction.set(receiverRef, {
        'uid': senderId,
        'email': senderEmail,
        'displayName': senderName,
        'addedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      transaction.set(senderRef, {
        'uid': receiverId,
        'email': receiverEmail,
        'displayName': receiverName,
        'addedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  // Decline a friend request
  Future<void> declineFriendRequest(String requestId) async {
    await _firestore.collection("friend_requests").doc(requestId).update({
      'status': 'declined',
    });
  }

  // Add friend by display name OR email (saves to Firebase)
  Future<void> addFriendByNameOrEmail(String identifier) async {
    return sendFriendRequest(identifier);
  }

  // Add friend by display name and email (saves to Firebase)
  Future<void> addFriendByNameAndEmail(String name, String email) async {
    if (name.trim().isNotEmpty && email.trim().isEmpty) {
      return addFriendByNameOrEmail(name);
    }
    if (email.trim().isNotEmpty && name.trim().isEmpty) {
      return addFriendByNameOrEmail(email);
    }

    final String friendName = name.trim();
    final String friendEmail = email.trim().toLowerCase();
    final User? currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw Exception("No user logged in.");
    }

    if (friendName.isEmpty && friendEmail.isEmpty) {
      throw Exception("Please enter a name or email.");
    }

    return addFriendByNameOrEmail(
      friendEmail.isNotEmpty ? friendEmail : friendName,
    );
  }

  // Remove a friend
  Future<void> removeFriend(String friendUID) async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) return;

    await _firestore
        .collection("Users")
        .doc(currentUser.uid)
        .collection("friends")
        .doc(friendUID)
        .delete();
  }

  Future<void> sendMessage(String receiverID, String message) async {
    final String currentUserID = _auth.currentUser!.uid;
    final String currentUserEmail = _auth.currentUser!.email!;
    final Timestamp timestamp = Timestamp.now();
    await _ensureDirectChatRoom(currentUserID, receiverID);

    Message newMessage = Message(
      senderID: currentUserID,
      senderEmail: currentUserEmail,
      receiverID: receiverID,
      message: message,
      timestamp: timestamp,
    );

    List<String> ids = [currentUserID, receiverID];
    ids.sort();
    String chatRoomID = ids.join('_');

    final messageRef = await _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .add(newMessage.toMap());
    unawaited(
      SupabaseService.dispatchFcmNotification({
        'type': 'new_message',
        'chatRoomId': chatRoomID,
        'messageId': messageRef.id,
      }),
    );
  }

  Future<void> sendGroupMessage(String chatRoomId, String message) async {
    final User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception("No user logged in.");
    }

    final DocumentSnapshot<Map<String, dynamic>> groupDoc = await _firestore
        .collection("chat_rooms")
        .doc(chatRoomId)
        .get();
    final Map<String, dynamic>? groupData = groupDoc.data();
    final List<String> participants = List<String>.from(
      groupData?['participants'] ?? const [],
    );

    if (!groupDoc.exists ||
        groupData?['type'] != 'group' ||
        !participants.contains(currentUser.uid)) {
      throw Exception("You are not a member of this group chat.");
    }

    final String senderEmail = currentUser.email ?? "";
    final String senderName = currentUser.displayName?.trim().isNotEmpty == true
        ? currentUser.displayName!.trim()
        : senderEmail.split('@').first;
    final Message newMessage = Message(
      senderID: currentUser.uid,
      senderEmail: senderEmail,
      receiverID: chatRoomId,
      message: message,
      timestamp: Timestamp.now(),
    );

    final messageRef = await _firestore
        .collection("chat_rooms")
        .doc(chatRoomId)
        .collection("messages")
        .add({...newMessage.toMap(), 'senderName': senderName});
    unawaited(
      SupabaseService.dispatchFcmNotification({
        'type': 'new_message',
        'chatRoomId': chatRoomId,
        'messageId': messageRef.id,
      }),
    );
  }

  Stream<QuerySnapshot> getMessages(String userID, String otherUserID) {
    List<String> ids = [userID, otherUserID]..sort();
    String chatRoomID = ids.join('_');

    _ensureDirectChatRoom(ids[0], ids[1]);

    return _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .orderBy("timestamp", descending: false)
        .snapshots();
  }

  Stream<QuerySnapshot> getMessagesForRoom(String chatRoomId) {
    return _firestore
        .collection("chat_rooms")
        .doc(chatRoomId)
        .collection("messages")
        .orderBy("timestamp", descending: false)
        .snapshots();
  }

  Future<void> _ensureDirectChatRoom(String firstUserId, String secondUserId) {
    final List<String> participants = [firstUserId, secondUserId]..sort();
    final String chatRoomId = participants.join('_');

    return _firestore.collection("chat_rooms").doc(chatRoomId).set({
      'type': 'direct',
      'participants': participants,
    }, SetOptions(merge: true));
  }
}
