import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../features/calls/presentation/bloc/call_bloc.dart';
import '../features/calls/presentation/bloc/call_event.dart';
import '../components/my_drawer.dart';
import '../services/chat_service.dart';
import '../services/presence_service.dart';
import '../services/push_notification_service.dart';
import 'chat_page.dart';
import 'friend_requests_page.dart';
import 'profile_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final ChatService _chatService = ChatService();
  final PresenceService _presenceService = PresenceService();
  late Stream<List<Map<String, dynamic>>> _friendsStream;
  late Stream<List<Map<String, dynamic>>> _groupChatsStream;
  Timer? _presenceHeartbeat;
  bool _showGroups = false;

  void _startAudioCall(String receiverId, String receiverName) {
    if (receiverId.isEmpty) return;
    final bloc = context.read<CallBloc>();
    bloc.add(
      StartAudioCall(
        receiverId: receiverId,
        receiverName: receiverName,
        conversationId: 'direct_$receiverId',
      ),
    );
  }

  void _startVideoCall(String receiverId, String receiverName) {
    if (receiverId.isEmpty) return;
    final bloc = context.read<CallBloc>();
    bloc.add(
      StartVideoCall(
        receiverId: receiverId,
        receiverName: receiverName,
        conversationId: 'direct_$receiverId',
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _friendsStream = _chatService.getFriendsStream();
    _groupChatsStream = _chatService.getGroupChatsStream();

    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId != null) {
      _updatePresence(userId, isOnline: true);
      _startPresenceHeartbeat(userId);
      context.read<CallBloc>().add(ListenIncomingCalls(userId));
      unawaited(
        PushNotificationService.instance
            .start(userId)
            .catchError(_reportAsyncError),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    if (state == AppLifecycleState.resumed) {
      _updatePresence(userId, isOnline: true);
      _startPresenceHeartbeat(userId);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _presenceHeartbeat?.cancel();
      _presenceHeartbeat = null;
      _updatePresence(userId, isOnline: false);
    }
  }

  void _startPresenceHeartbeat(String userId) {
    _presenceHeartbeat?.cancel();
    _presenceHeartbeat = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _updatePresence(userId, isOnline: true),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenceHeartbeat?.cancel();
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId != null) {
      _updatePresence(userId, isOnline: false);
    }
    super.dispose();
  }

  void _updatePresence(String userId, {required bool isOnline}) {
    unawaited(
      _presenceService
          .setStatus(userId, isOnline: isOnline)
          .catchError(_reportAsyncError),
    );
  }

  void _reportAsyncError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
  }

  void _retryFirestoreStreams() {
    setState(() {
      _friendsStream = _chatService.getFriendsStream();
      _groupChatsStream = _chatService.getGroupChatsStream();
    });
  }

  String _resolveDisplayName(Map<String, dynamic> user) {
    final String email = (user["email"] as String?)?.trim() ?? "";
    final String fallback = email.contains('@')
        ? email.split('@').first
        : (email.isNotEmpty ? email : "User");
    final String displayName = (user["displayName"] as String?)?.trim() ?? "";
    return displayName.isNotEmpty ? displayName : fallback;
  }

  void _showAddFriendDialog() {
    final TextEditingController searchController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Add Friend"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "Enter the display name or email address of the registered user:",
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: "Name or Email",
                      hintText: "e.g. omar or omar@email.com",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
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
                          final queryText = searchController.text.trim();
                          if (queryText.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Enter a name or email address."),
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            isLoading = true;
                          });

                          final scaffoldMessenger = ScaffoldMessenger.of(
                            context,
                          );
                          final navigator = Navigator.of(dialogContext);

                          try {
                            await _chatService.addFriendByNameOrEmail(
                              queryText,
                            );
                            if (mounted) {
                              navigator.pop();
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    "Friend request sent to '$queryText'.",
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() {
                              isLoading = false;
                            });
                            if (mounted) {
                              scaffoldMessenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.toString().replaceAll("Exception: ", ""),
                                  ),
                                  backgroundColor: Colors.red,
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
    ).whenComplete(() {
      searchController.dispose();
    });
  }

  Future<void> _showCreateGroupDialog() async {
    final TextEditingController groupNameController = TextEditingController();
    final Set<String> selectedUserIds = {};
    final usersStream = _chatService.getFriendsStream();
    bool isLoading = false;

    try {
      final String? chatRoomId = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text("Create Group Chat"),
                content: SizedBox(
                  width: 420,
                  height: 420,
                  child: Column(
                    children: [
                      TextField(
                        controller: groupNameController,
                        decoration: const InputDecoration(
                          labelText: "Group name",
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text("Select people to add"),
                      ),
                      const SizedBox(height: 8),
                      if (!_showGroups) _buildIncomingFriendRequests(),
                      Expanded(
                        child: StreamBuilder<List<Map<String, dynamic>>>(
                          stream: usersStream,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Center(
                                child: Text("Error: ${snapshot.error}"),
                              );
                            }
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }

                            final users = (snapshot.data ?? []).where((user) {
                              final uid = user['uid'] as String? ?? '';
                              return uid.isNotEmpty;
                            }).toList();

                            if (users.isEmpty) {
                              return const Center(
                                child: Text(
                                  "Add friends before creating a group.",
                                ),
                              );
                            }

                            return ListView.builder(
                              itemCount: users.length,
                              itemBuilder: (context, index) {
                                final user = users[index];
                                final uid = user['uid'] as String;
                                final name = _resolveDisplayName(user);
                                final email = user['email'] as String? ?? '';

                                return CheckboxListTile(
                                  value: selectedUserIds.contains(uid),
                                  title: Text(name),
                                  subtitle: email.isEmpty ? null : Text(email),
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
                    ],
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
                            final name = groupNameController.text.trim();
                            if (name.isEmpty) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text("Enter a group name."),
                                ),
                              );
                              return;
                            }
                            if (selectedUserIds.isEmpty) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    "Select at least one other user.",
                                  ),
                                ),
                              );
                              return;
                            }

                            setDialogState(() {
                              isLoading = true;
                            });

                            try {
                              final id = await _chatService.createGroupChat(
                                name: name,
                                participantIds: selectedUserIds.toList(),
                              );
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext, id);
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
                        : const Text("Create"),
                  ),
                ],
              );
            },
          );
        },
      );

      if (chatRoomId != null && mounted) {
        final groupName = groupNameController.text.trim();
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatPage(
              receiverName: groupName,
              receiverEmail: '',
              receiverID: '',
              isGroupChat: true,
              chatRoomID: chatRoomId,
            ),
          ),
        );
      }
    } finally {
      groupNameController.dispose();
    }
  }

  void _confirmRemoveFriend(String friendUID, String friendName) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Remove Friend"),
        content: Text(
          "Are you sure you want to remove $friendName from your friends?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(dialogContext);
              navigator.pop();
              await _chatService.removeFriend(friendUID);
              if (mounted) {
                scaffoldMessenger.showSnackBar(
                  SnackBar(content: Text("Removed $friendName")),
                );
              }
            },
            child: const Text("Remove", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingFriendRequests() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _chatService.getIncomingFriendRequestsStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Text(
              'Unable to load friend requests: ${snapshot.error}',
              style: const TextStyle(color: Colors.red),
            ),
          );
        }
        final requests = snapshot.data ?? const [];
        if (requests.isEmpty) return const SizedBox.shrink();

        return Card(
          margin: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ListTile(
                  dense: true,
                  leading: Icon(Icons.person_add_alt_1),
                  title: Text(
                    'Friend requests',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final request in requests.take(3))
                  ListTile(
                    dense: true,
                    title: Text(request['senderName'] as String? ?? 'Someone'),
                    subtitle: Text(request['senderEmail'] as String? ?? ''),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Accept request',
                          onPressed: () =>
                              _respondToFriendRequest(request, accept: true),
                          icon: const Icon(
                            Icons.check_circle_outline,
                            color: Colors.green,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Decline request',
                          onPressed: () =>
                              _respondToFriendRequest(request, accept: false),
                          icon: const Icon(
                            Icons.cancel_outlined,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (requests.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('+${requests.length - 3} more requests'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _respondToFriendRequest(
    Map<String, dynamic> request, {
    required bool accept,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (accept) {
        await _chatService.acceptFriendRequest(request);
      } else {
        await _chatService.declineFriendRequest(request['id'] as String);
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Friend request accepted.' : 'Friend request declined.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(error.toString().replaceAll('Exception: ', ''))),
      );
    }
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
    final secondaryTextColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xFF7B8780);
    final currentUser = FirebaseAuth.instance.currentUser;
    final displayName = currentUser?.displayName?.trim();
    final greetingName = displayName?.isNotEmpty == true
        ? displayName!
        : (currentUser?.email?.split('@').first ?? 'there');

    return Scaffold(
      backgroundColor: backgroundColor,
      drawer: const MyDrawer(),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _showGroups ? 'Your groups' : 'Your conversations',
                          style: TextStyle(
                            color: titleColor,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Good to see you, $greetingName.',
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _showGroups ? 'Show conversations' : 'Show groups',
                    onPressed: () {
                      setState(() {
                        _showGroups = !_showGroups;
                      });
                    },
                    icon: Icon(
                      _showGroups
                          ? Icons.chat_bubble_outline
                          : Icons.groups_outlined,
                      color: titleColor,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Friend Requests',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const FriendRequestsPage(),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.person_add_alt_1_outlined,
                      color: titleColor,
                    ),
                  ),
                  Builder(
                    builder: (drawerContext) => IconButton(
                      tooltip: 'Open menu',
                      onPressed: () => Scaffold.of(drawerContext).openDrawer(),
                      icon: const Icon(Icons.menu),
                      color: titleColor,
                    ),
                  ),
                  Builder(
                    builder: (avatarContext) => InkWell(
                      onTap: () => Navigator.of(avatarContext).push(
                        MaterialPageRoute(
                          builder: (context) => const ProfilePage(),
                        ),
                      ),
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFF245A46),
                        child: Text(
                          greetingName.isEmpty
                              ? '?'
                              : greetingName[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _showGroups ? 'GROUP CHATS' : 'MESSAGES',
                  style: TextStyle(
                    color: secondaryTextColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: IndexedStack(
                index: _showGroups ? 1 : 0,
                children: [_buildFriendsList(), _buildGroupChatsList()],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: _showGroups
                      ? _showCreateGroupDialog
                      : _showAddFriendDialog,
                  icon: const Icon(Icons.add),
                  label: Text(
                    _showGroups ? 'Create group' : 'Send friend request',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF245A46),
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupChatsList() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _groupChatsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          if (error is FirebaseException && error.code == "permission-denied") {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      "Firestore denied access to your groups. "
                      "Retry to reconnect after the rules update.",
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _retryFirestoreStreams,
                      icon: const Icon(Icons.refresh),
                      label: const Text("Retry"),
                    ),
                  ],
                ),
              ),
            );
          }
          return Center(child: Text("Error: ${snapshot.error}"));
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final groups = snapshot.data ?? [];
        if (groups.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.groups,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  const Text("No group chats yet."),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _showCreateGroupDialog,
                    icon: const Icon(Icons.group_add),
                    label: const Text("Create Group"),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          itemCount: groups.length,
          itemBuilder: (context, index) {
            final group = groups[index];
            final name = group['groupName'] as String? ?? 'Group Chat';
            final roomId = group['id'] as String;
            final members = List<String>.from(
              group['participants'] ?? const [],
            );

            return ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.secondary,
                child: const Icon(Icons.groups_outlined),
              ),
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${members.length} ${members.length == 1 ? 'member' : 'members'}',
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      receiverName: name,
                      receiverEmail: '',
                      receiverID: '',
                      isGroupChat: true,
                      chatRoomID: roomId,
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildFriendsList() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _friendsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          if (error is FirebaseException && error.code == "permission-denied") {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 60,
                      color: Colors.amber,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Firestore Permission Required",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Firestore denied access to your friend list. "
                      "Retry to reconnect after the rules update.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _retryFirestoreStreams,
                      icon: const Icon(Icons.refresh),
                      label: const Text("Retry"),
                    ),
                  ],
                ),
              ),
            );
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                "Error: ${snapshot.error}",
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final friends = snapshot.data ?? [];

        if (friends.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(25.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.group_add,
                    size: 80,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "No friends added yet",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Tap 'Add Friend' or '+' to add friends by their display name and email.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
          itemCount: friends.length,
          itemBuilder: (context, index) {
            final friend = friends[index];
            final String friendName = _resolveDisplayName(friend);
            final String friendEmail = (friend["email"] as String?) ?? "";

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onLongPress: () =>
                    _confirmRemoveFriend(friend["uid"], friendName),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatPage(
                        receiverName: friendName,
                        receiverEmail: friendEmail,
                        receiverID: friend["uid"],
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: const Color(0xFFE6EFEA),
                        child: Text(
                          friendName.isEmpty
                              ? '?'
                              : friendName[0].toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF245A46),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              friendName,
                              style: TextStyle(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? Theme.of(context).colorScheme.onSurface
                                    : const Color(0xFF203A30),
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (friendEmail.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                friendEmail,
                                style: TextStyle(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant
                                      : const Color(0xFF7B8780),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.call_outlined,
                          color: Color(0xFF245A46),
                          size: 20,
                        ),
                        tooltip: 'Audio Call',
                        onPressed: () =>
                            _startAudioCall(friend["uid"], friendName),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.videocam_outlined,
                          color: Color(0xFF245A46),
                          size: 22,
                        ),
                        tooltip: 'Video Call',
                        onPressed: () =>
                            _startVideoCall(friend["uid"], friendName),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
