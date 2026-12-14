import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../auth/auth_service.dart';
import '../components/chat_bubble.dart';
import '../services/chat_service.dart';
import '../features/calls/presentation/bloc/call_bloc.dart';
import '../features/calls/presentation/bloc/call_event.dart';

class ChatPage extends StatefulWidget {
  final String receiverName;
  final String receiverEmail;
  final String receiverID;
  final bool isGroupChat;
  final String? chatRoomID;

  const ChatPage({
    super.key,
    required this.receiverName,
    required this.receiverEmail,
    required this.receiverID,
    this.isGroupChat = false,
    this.chatRoomID,
  }) : assert(!isGroupChat || chatRoomID != null);

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final ChatService _chatService = ChatService();
  final AuthService _authService = AuthService();
  final FocusNode myFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  late final Stream<QuerySnapshot> _messagesStream;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _presenceStream;
  Timer? _presenceRefreshTimer;

  bool get _isDarkMode => Theme.of(context).brightness == Brightness.dark;
  Color get _backgroundColor =>
      _isDarkMode ? const Color(0xFF161D19) : const Color(0xFFF9FAF8);
  Color get _primaryTextColor =>
      _isDarkMode ? const Color(0xFFE6EFEA) : const Color(0xFF203A30);
  Color get _secondaryTextColor =>
      _isDarkMode ? const Color(0xFFADB9B1) : const Color(0xFF6F8177);
  Color get _mutedTextColor =>
      _isDarkMode ? const Color(0xFF9BAAA1) : const Color(0xFF718078);
  Color get _accentColor =>
      _isDarkMode ? const Color(0xFF8BC5A7) : const Color(0xFF245A46);

  @override
  void initState() {
    super.initState();
    final String senderID = _authService.getCurrentUser()!.uid;
    _messagesStream = widget.isGroupChat
        ? _chatService.getMessagesForRoom(widget.chatRoomID!)
        : _chatService.getMessages(widget.receiverID, senderID);
    if (!widget.isGroupChat) {
      _presenceStream = _chatService.getUserPresenceStream(widget.receiverID);
      _presenceRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    }

    myFocusNode.addListener(() {
      if (myFocusNode.hasFocus) {
        Future.delayed(const Duration(milliseconds: 500), () => scrollDown());
      }
    });

    Future.delayed(const Duration(milliseconds: 500), () => scrollDown());
  }

  @override
  void dispose() {
    myFocusNode.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    _presenceRefreshTimer?.cancel();
    super.dispose();
  }

  void scrollDown() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(seconds: 1),
        curve: Curves.fastOutSlowIn,
      );
    }
  }

  void sendMessage() async {
    if (_messageController.text.isNotEmpty) {
      try {
        if (widget.isGroupChat) {
          await _chatService.sendGroupMessage(
            widget.chatRoomID!,
            _messageController.text,
          );
        } else {
          await _chatService.sendMessage(
            widget.receiverID,
            _messageController.text,
          );
        }
        _messageController.clear();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceAll("Exception: ", ""))),
          );
        }
        return;
      }
    }

    scrollDown();
  }

  Future<void> _startCall(bool video) async {
    final permissions = video
        ? <Permission>[Permission.microphone, Permission.camera]
        : <Permission>[Permission.microphone];
    final statuses = await permissions.request();
    if (statuses.values.any(
      (status) => status.isDenied || status.isPermanentlyDenied,
    )) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone and camera permissions are required.'),
        ),
      );
      return;
    }

    if (!mounted) return;
    final callerId = _authService.getCurrentUser()?.uid ?? '';
    final String receiverId;
    final String receiverName;
    final String conversationId;
    final String? groupId;
    final List<String> receiverIds;
    if (widget.isGroupChat) {
      final groupIdValue = widget.chatRoomID!;
      try {
        final groupSnapshot = await FirebaseFirestore.instance
            .collection('chat_rooms')
            .doc(groupIdValue)
            .get();
        final group = groupSnapshot.data();
        final members = List<String>.from(group?['participants'] ?? const []);
        if (!groupSnapshot.exists ||
            group?['type'] != 'group' ||
            !members.contains(callerId)) {
          throw Exception('You are not a member of this group.');
        }
        receiverIds = members.where((id) => id != callerId).toSet().toList();
        if (receiverIds.isEmpty) {
          throw Exception('Add another member before starting a group call.');
        }
        receiverId = '';
        receiverName =
            (group?['groupName'] as String?)?.trim().isNotEmpty == true
            ? (group?['groupName'] as String).trim()
            : 'Group';
        conversationId = groupIdValue;
        groupId = groupIdValue;
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(error.toString().replaceFirst('Exception: ', '')),
            ),
          );
        }
        return;
      }
    } else {
      final ids = [callerId, widget.receiverID]..sort();
      receiverId = widget.receiverID;
      receiverName = widget.receiverName;
      conversationId = ids.join('_');
      groupId = null;
      receiverIds = const [];
    }

    if (!mounted) return;
    final bloc = context.read<CallBloc>();
    bloc.add(
      video
          ? StartVideoCall(
              receiverId: receiverId,
              receiverName: receiverName,
              conversationId: conversationId,
              receiverIds: receiverIds,
              groupId: groupId,
            )
          : StartAudioCall(
              receiverId: receiverId,
              receiverName: receiverName,
              conversationId: conversationId,
              receiverIds: receiverIds,
              groupId: groupId,
            ),
    );
  }

  Future<void> _showAddMembersDialog() async {
    final String? roomId = widget.chatRoomID;
    if (roomId == null) return;

    try {
      final group = await _chatService.getGroupChat(roomId);
      if (group == null) {
        throw Exception("Group chat not found.");
      }
      if (!mounted) return;

      final Set<String> existingMemberIds = Set<String>.from(
        List<String>.from(group['participants'] ?? const []),
      );
      final Set<String> selectedUserIds = {};
      final usersStream = _chatService.getFriendsStream();
      bool isLoading = false;

      final int? addedCount = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text("Add People"),
                content: SizedBox(
                  width: 420,
                  height: 380,
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: usersStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text("Error: ${snapshot.error}"));
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final users = (snapshot.data ?? []).where((user) {
                        final uid = user['uid'] as String? ?? '';
                        return uid.isNotEmpty &&
                            uid != _chatService.currentUserId &&
                            !existingMemberIds.contains(uid);
                      }).toList();

                      if (users.isEmpty) {
                        return const Center(
                          child: Text("There are no more friends to add."),
                        );
                      }

                      return ListView.builder(
                        itemCount: users.length,
                        itemBuilder: (context, index) {
                          final user = users[index];
                          final uid = user['uid'] as String;
                          final name = (user['displayName'] as String?)?.trim();
                          final email = user['email'] as String? ?? '';

                          return CheckboxListTile(
                            value: selectedUserIds.contains(uid),
                            title: Text(
                              name?.isNotEmpty == true ? name! : email,
                            ),
                            subtitle: name?.isNotEmpty == true
                                ? Text(email)
                                : null,
                            onChanged: isLoading
                                ? null
                                : (selected) {
                                    setDialogState(() {
                                      if (selected == true) {
                                        selectedUserIds.add(uid);
                                      } else {
                                        selectedUserIds.remove(uid);
                                      }
                                    });
                                  },
                          );
                        },
                      );
                    },
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isLoading
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text("Cancel"),
                  ),
                  ElevatedButton(
                    onPressed: isLoading
                        ? null
                        : () async {
                            if (selectedUserIds.isEmpty) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text("Select at least one person."),
                                ),
                              );
                              return;
                            }

                            setDialogState(() {
                              isLoading = true;
                            });
                            try {
                              final count = selectedUserIds.length;
                              await _chatService.addGroupMembers(
                                roomId,
                                selectedUserIds.toList(),
                              );
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext, count);
                              }
                            } catch (e) {
                              setDialogState(() {
                                isLoading = false;
                              });
                              if (dialogContext.mounted) {
                                ScaffoldMessenger.of(
                                  dialogContext,
                                ).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      e.toString().replaceAll(
                                        "Exception: ",
                                        "",
                                      ),
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("Add"),
                  ),
                ],
              );
            },
          );
        },
      );

      if (addedCount != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Added $addedCount people to the group.")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll("Exception: ", ""))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 10),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Home'),
                    style: TextButton.styleFrom(
                      foregroundColor: _accentColor,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                  const Spacer(),
                  if (widget.isGroupChat)
                    IconButton(
                      onPressed: _showAddMembersDialog,
                      icon: const Icon(Icons.person_add_alt_1),
                      color: _accentColor,
                      tooltip: 'Add people',
                    ),
                  if (widget.isGroupChat)
                    IconButton(
                      onPressed: () => _startCall(false),
                      icon: const Icon(Icons.call_outlined),
                      color: _accentColor,
                      tooltip: 'Start group audio call',
                    ),
                  if (widget.isGroupChat)
                    IconButton(
                      onPressed: () => _startCall(true),
                      icon: const Icon(Icons.videocam_outlined),
                      color: _accentColor,
                      tooltip: 'Start group video call',
                    ),
                  if (!widget.isGroupChat)
                    IconButton(
                      onPressed: () => _startCall(false),
                      icon: const Icon(Icons.call_outlined),
                      color: _accentColor,
                      tooltip: 'Start audio call',
                    ),
                  if (!widget.isGroupChat)
                    IconButton(
                      onPressed: () => _startCall(true),
                      icon: const Icon(Icons.videocam_outlined),
                      color: _accentColor,
                      tooltip: 'Start video call',
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: _isDarkMode
                        ? const Color(0xFF34453C)
                        : const Color(0xFFE6EFEA),
                    child: Text(
                      widget.receiverName.isEmpty
                          ? '?'
                          : widget.receiverName[0].toUpperCase(),
                      style: TextStyle(
                        color: _accentColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.receiverName,
                          style: TextStyle(
                            color: _primaryTextColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        _buildPresenceStatus(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildMessageList()),
            _buildUserInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildPresenceStatus() {
    if (widget.isGroupChat) {
      return Text(
        'Group conversation',
        style: TextStyle(color: _secondaryTextColor, fontSize: 12),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _presenceStream,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final lastSeen = data?['lastSeen'];
        final isOnline =
            data?['isOnline'] == true &&
            lastSeen is Timestamp &&
            DateTime.now().difference(lastSeen.toDate()) <
                const Duration(minutes: 2);

        return Row(
          children: [
            Icon(
              Icons.circle,
              color: isOnline ? Colors.green : _mutedTextColor,
              size: 8,
            ),
            const SizedBox(width: 6),
            Text(
              isOnline ? 'Online' : 'Offline',
              style: TextStyle(color: _secondaryTextColor, fontSize: 12),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMessageList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _messagesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Unable to load messages.',
              style: TextStyle(color: _secondaryTextColor),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: _accentColor));
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return Center(
            child: Text(
              'Start your conversation here.',
              style: TextStyle(color: _secondaryTextColor),
            ),
          );
        }

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
          itemCount: docs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Center(
                  child: Text(
                    _dateLabelFor(docs.first),
                    style: TextStyle(
                      color: _mutedTextColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }
            return _buildMessageItem(docs[index - 1]);
          },
        );
      },
    );
  }

  String _dateLabelFor(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final timestamp = data['timestamp'];
    if (timestamp is! Timestamp) return 'MESSAGES';

    final date = timestamp.toDate();
    final time = TimeOfDay.fromDateTime(date).format(context).toUpperCase();
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return 'TODAY · $time';
    }

    return '${date.month}/${date.day}/${date.year} · $time';
  }

  Widget _buildMessageItem(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    bool isCurrentUser = data['senderID'] == _authService.getCurrentUser()!.uid;
    final String senderName =
        data['senderName'] as String? ??
        data['senderEmail'] as String? ??
        'Member';

    var alignment = isCurrentUser
        ? Alignment.centerRight
        : Alignment.centerLeft;

    return Container(
      alignment: alignment,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: isCurrentUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (widget.isGroupChat)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                isCurrentUser ? 'You' : senderName,
                style: TextStyle(
                  color: _mutedTextColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ChatBubble(message: data["message"], isCurrentUser: isCurrentUser),
        ],
      ),
    );
  }

  Widget _buildUserInput() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'MESSAGE',
              style: TextStyle(
                color: _mutedTextColor,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: _isDarkMode ? const Color(0xFF252E29) : Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _messageController,
                  focusNode: myFocusNode,
                  minLines: 1,
                  maxLines: 2,
                  textInputAction: TextInputAction.newline,
                  style: TextStyle(color: _primaryTextColor, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Type a message',
                    hintStyle: TextStyle(
                      color: _secondaryTextColor,
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 7),
                  ),
                ),
                Text(
                  'Your message will be sent in this conversation.',
                  style: TextStyle(color: _secondaryTextColor, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton(
              onPressed: sendMessage,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF245A46),
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Send message'),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_upward, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
