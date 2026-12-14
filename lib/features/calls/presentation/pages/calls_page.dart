import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import '../../../../services/chat_service.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';
import '../../domain/usecases/get_call_history_usecase.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';

class CallsPage extends StatefulWidget {
  const CallsPage({super.key});

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  final ChatService _chatService = ChatService();
  String? get _currentUserId => FirebaseAuth.instance.currentUser?.uid;

  void _startAudioCall(String receiverId, String receiverName, String? photo) {
    if (receiverId.isEmpty) return;
    context.read<CallBloc>().add(
      StartAudioCall(
        receiverId: receiverId,
        receiverName: receiverName,
        receiverPhoto: photo,
        conversationId: 'direct_$receiverId',
      ),
    );
  }

  void _startVideoCall(String receiverId, String receiverName, String? photo) {
    if (receiverId.isEmpty) return;
    context.read<CallBloc>().add(
      StartVideoCall(
        receiverId: receiverId,
        receiverName: receiverName,
        receiverPhoto: photo,
        conversationId: 'direct_$receiverId',
      ),
    );
  }

  Future<void> _redialGroupCall(CallEntity call) async {
    final groupId = call.groupId;
    final currentUserId = _currentUserId;
    if (groupId == null || currentUserId == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('chat_rooms')
          .doc(groupId)
          .get();
      final data = snapshot.data();
      final members = List<String>.from(data?['participants'] ?? const []);
      if (!snapshot.exists ||
          data?['type'] != 'group' ||
          !members.contains(currentUserId)) {
        throw Exception('You are no longer a member of this group.');
      }

      final receiverIds = members
          .where((id) => id != currentUserId)
          .toSet()
          .toList();
      final groupName = (data?['groupName'] as String?)?.trim();
      final receiverName = groupName?.isNotEmpty == true
          ? groupName!
          : call.receiverName;
      final event = call.callType == CallType.video
          ? StartVideoCall(
              receiverId: '',
              receiverName: receiverName,
              conversationId: groupId,
              receiverIds: receiverIds,
              groupId: groupId,
            )
          : StartAudioCall(
              receiverId: '',
              receiverName: receiverName,
              conversationId: groupId,
              receiverIds: receiverIds,
              groupId: groupId,
            );
      if (!mounted) return;
      context.read<CallBloc>().add(event);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  void _showNewCallModal() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  "Call a Friend",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _chatService.getFriendsStream(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final friends = snapshot.data ?? [];
                    if (friends.isEmpty) {
                      return const Center(
                        child: Text("No friends found. Add friends first!"),
                      );
                    }
                    return ListView.builder(
                      itemCount: friends.length,
                      itemBuilder: (context, index) {
                        final friend = friends[index];
                        final name =
                            (friend['displayName'] as String?)
                                    ?.trim()
                                    .isNotEmpty ==
                                true
                            ? friend['displayName'] as String
                            : (friend['email'] as String? ?? 'Friend');
                        final uid = friend['uid'] as String? ?? '';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFF245A46),
                            child: Text(
                              name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          title: Text(name),
                          subtitle: Text(friend['email'] as String? ?? ''),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.call,
                                  color: Color(0xFF245A46),
                                ),
                                onPressed: () {
                                  Navigator.pop(context);
                                  _startAudioCall(uid, name, null);
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.videocam,
                                  color: Color(0xFF245A46),
                                ),
                                onPressed: () {
                                  Navigator.pop(context);
                                  _startVideoCall(uid, name, null);
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final backgroundColor = isDark
        ? theme.colorScheme.surface
        : const Color(0xFFF9FAF8);
    final titleColor = isDark
        ? theme.colorScheme.onSurface
        : const Color(0xFF203A30);
    final currentUserId = _currentUserId;

    if (currentUserId == null || currentUserId.isEmpty) {
      return const Scaffold(
        body: Center(child: Text("Please log in to view call history.")),
      );
    }

    final getCallHistoryUseCase = context.read<GetCallHistoryUseCase>();

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          "Calls",
          style: TextStyle(color: titleColor, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_call, color: Color(0xFF245A46)),
            onPressed: _showNewCallModal,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showNewCallModal,
        backgroundColor: const Color(0xFF245A46),
        icon: const Icon(Icons.call, color: Colors.white),
        label: const Text("New Call", style: TextStyle(color: Colors.white)),
      ),
      body: StreamBuilder<List<CallEntity>>(
        stream: getCallHistoryUseCase(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text("Error loading calls: ${snapshot.error}"),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final calls = snapshot.data ?? [];
          if (calls.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.phone_missed,
                      size: 70,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "No recent calls",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Your call history will appear here. Tap 'New Call' to call a friend!",
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: calls.length,
            itemBuilder: (context, index) {
              final call = calls[index];
              final isOutgoing = call.callerId == currentUserId;
              final contactName = call.isGroupCall
                  ? call.receiverName
                  : isOutgoing
                  ? call.receiverName
                  : call.callerName;
              final contactId = call.isGroupCall
                  ? call.groupId ?? ''
                  : isOutgoing
                  ? call.receiverId
                  : call.callerId;
              final contactPhoto = call.isGroupCall
                  ? null
                  : isOutgoing
                  ? call.receiverPhoto
                  : call.callerPhoto;

              IconData statusIcon;
              Color statusColor;
              String statusText;

              if (call.status == CallStatus.missed) {
                statusIcon = Icons.call_missed;
                statusColor = Colors.red;
                statusText = "Missed";
              } else if (call.status == CallStatus.rejected) {
                statusIcon = Icons.call_end;
                statusColor = Colors.orange;
                statusText = "Declined";
              } else if (call.status == CallStatus.cancelled) {
                statusIcon = Icons.call_made;
                statusColor = Colors.grey;
                statusText = "Cancelled";
              } else if (isOutgoing) {
                statusIcon = Icons.call_made;
                statusColor = Colors.green;
                statusText = "Outgoing";
              } else {
                statusIcon = Icons.call_received;
                statusColor = Colors.blue;
                statusText = "Incoming";
              }

              final formattedTime = _formatTimestamp(call.createdAt);
              final durationText = call.durationSeconds > 0
                  ? " · ${_formatDuration(call.durationSeconds)}"
                  : "";

              return Card(
                elevation: 0.5,
                margin: const EdgeInsets.symmetric(vertical: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE6EFEA),
                    child: Text(
                      contactName.isEmpty ? '?' : contactName[0].toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF245A46),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    contactName,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: call.status == CallStatus.missed
                          ? Colors.red
                          : titleColor,
                    ),
                  ),
                  subtitle: Row(
                    children: [
                      Icon(statusIcon, size: 14, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        "$statusText · $formattedTime$durationText",
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: Icon(
                      call.isGroupCall
                          ? Icons.groups
                          : call.callType == CallType.video
                          ? Icons.videocam
                          : Icons.call,
                      color: const Color(0xFF245A46),
                    ),
                    onPressed: () {
                      if (call.isGroupCall) {
                        _redialGroupCall(call);
                      } else if (call.callType == CallType.video) {
                        _startVideoCall(contactId, contactName, contactPhoto);
                      } else {
                        _startAudioCall(contactId, contactName, contactPhoto);
                      }
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _formatTimestamp(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);
    if (diff.inDays == 0) {
      final hour = dateTime.hour > 12
          ? dateTime.hour - 12
          : (dateTime.hour == 0 ? 12 : dateTime.hour);
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = dateTime.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else {
      return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
    }
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
