import 'package:flutter/material.dart';

class RingingAvatar extends StatefulWidget {
  final String? photoUrl;
  final String displayName;
  final double radius;

  const RingingAvatar({
    super.key,
    required this.photoUrl,
    required this.displayName,
    this.radius = 58,
  });

  @override
  State<RingingAvatar> createState() => _RingingAvatarState();
}

class _RingingAvatarState extends State<RingingAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.radius * 2;
    return SizedBox(
      width: size * 2.7,
      height: size * 2.7,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              for (var ring = 0; ring < 3; ring++) _buildRing(size, ring),
              Container(
                width: size + 12,
                height: size + 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF61D394), width: 3),
                ),
              ),
              child!,
            ],
          );
        },
        child: CircleAvatar(
          radius: widget.radius,
          backgroundColor: Colors.white12,
          backgroundImage: widget.photoUrl?.isNotEmpty == true
              ? NetworkImage(widget.photoUrl!)
              : null,
          child: widget.photoUrl?.isNotEmpty == true
              ? null
              : Text(
                  widget.displayName.isEmpty
                      ? '?'
                      : widget.displayName[0].toUpperCase(),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: widget.radius * 0.72,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildRing(double size, int ring) {
    final progress = (_controller.value + ring / 3) % 1;
    final scale = 1 + progress * 0.8;
    final opacity = (1 - progress) * 0.55;
    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF61D394), width: 3),
            ),
          ),
        ),
      ),
    );
  }
}
