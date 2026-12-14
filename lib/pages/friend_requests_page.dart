import 'package:flutter/material.dart';
import '../services/chat_service.dart';

class FriendRequestsPage extends StatefulWidget {
  const FriendRequestsPage({super.key});

  @override
  State<FriendRequestsPage> createState() => _FriendRequestsPageState();
}

class _FriendRequestsPageState extends State<FriendRequestsPage> {
  final ChatService _chatService = ChatService();
  final Set<String> _busyRequestIds = {};
  late final Stream<List<Map<String, dynamic>>> _incomingRequests;
  late final Stream<List<Map<String, dynamic>>> _outgoingRequests;

  @override
  void initState() {
    super.initState();
    _incomingRequests = _chatService.getIncomingFriendRequestsStream();
    _outgoingRequests = _chatService.getOutgoingFriendRequestsStream();
  }

  Future<void> _respondToRequest(
    Map<String, dynamic> request, {
    required bool accept,
  }) async {
    final requestId = request['id'] as String?;
    if (requestId == null || requestId.isEmpty) return;

    setState(() => _busyRequestIds.add(requestId));
    try {
      if (accept) {
        await _chatService.acceptFriendRequest(request);
      } else {
        await _chatService.declineFriendRequest(requestId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Friend request accepted.' : 'Friend request declined.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyRequestIds.remove(requestId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Friend requests'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Received'),
              Tab(text: 'Sent'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildRequestsList(_incomingRequests, isIncoming: true),
            _buildRequestsList(_outgoingRequests, isIncoming: false),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestsList(
    Stream<List<Map<String, dynamic>>> stream, {
    required bool isIncoming,
  }) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load ${isIncoming ? 'received' : 'sent'} requests: '
                '${snapshot.error}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final requests = snapshot.data ?? const [];
        if (requests.isEmpty) {
          return _buildEmptyState(isIncoming: isIncoming);
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: requests.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final request = requests[index];
            final requestId = request['id'] as String? ?? '';
            final isBusy = _busyRequestIds.contains(requestId);
            final displayName = isIncoming
                ? request['senderName'] as String? ?? 'Someone'
                : request['receiverName'] as String? ?? 'Someone';
            final email = isIncoming
                ? request['senderEmail'] as String? ?? ''
                : request['receiverEmail'] as String? ?? '';

            return ListTile(
              leading: CircleAvatar(
                child: Text(
                  displayName.trim().isEmpty
                      ? '?'
                      : displayName.trim()[0].toUpperCase(),
                ),
              ),
              title: Text(displayName),
              subtitle: Text(email.isEmpty ? 'Pending request' : email),
              trailing: isIncoming
                  ? Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Accept request',
                          onPressed: isBusy
                              ? null
                              : () => _respondToRequest(request, accept: true),
                          icon: isBusy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.check_circle_outline,
                                  color: Colors.green,
                                ),
                        ),
                        IconButton(
                          tooltip: 'Decline request',
                          onPressed: isBusy
                              ? null
                              : () => _respondToRequest(request, accept: false),
                          icon: const Icon(
                            Icons.cancel_outlined,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    )
                  : const Chip(
                      avatar: Icon(Icons.schedule, size: 16),
                      label: Text('Pending'),
                    ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState({required bool isIncoming}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isIncoming ? Icons.person_add_alt_1 : Icons.outgoing_mail,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              isIncoming ? 'No received requests' : 'No sent requests',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              isIncoming
                  ? 'New friend requests will appear here.'
                  : 'Friend requests you send will appear here.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
