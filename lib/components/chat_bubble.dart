import 'package:flutter/material.dart';

class ChatBubble extends StatelessWidget {
  final String message;
  final bool isCurrentUser;

  const ChatBubble({
    super.key,
    required this.message,
    required this.isCurrentUser,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.78,
      ),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? const Color(0xFF245A46)
            : (isDarkMode
                  ? Theme.of(context).colorScheme.secondary
                  : const Color(0xFFE7ECE5)),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: TextStyle(
          color: isCurrentUser
              ? Colors.white
              : (isDarkMode
                    ? Theme.of(context).colorScheme.onSecondary
                    : const Color(0xFF203A30)),
          fontSize: 15,
          height: 1.4,
        ),
      ),
    );
  }
}
