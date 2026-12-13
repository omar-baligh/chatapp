import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:livekit_client/livekit_client.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';
import '../bloc/call_state.dart';

class ActiveCallPage extends StatelessWidget {
  final CallEntity call;
  final Room room;

  const ActiveCallPage({super.key, required this.call, required this.room});

  String _formatDuration(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final remaining = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remaining';
  }

  RemoteParticipant? get _remoteParticipant =>
      room.remoteParticipants.values.isEmpty
      ? null
      : room.remoteParticipants.values.first;

  LocalVideoTrack? get _localVideoTrack {
    for (final publication
        in room.localParticipant?.videoTrackPublications ?? const []) {
      if (publication.track is LocalVideoTrack) {
        return publication.track as LocalVideoTrack;
      }
    }
    return null;
  }

  RemoteVideoTrack? get _remoteVideoTrack {
    final participant = _remoteParticipant;
    if (participant == null) return null;
    for (final publication in participant.videoTrackPublications) {
      if (publication.track is RemoteVideoTrack) {
        return publication.track as RemoteVideoTrack;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = call.callType == CallType.video;

    return BlocConsumer<CallBloc, CallState>(
      listener: (context, state) {
        if (state is CallEnded ||
            state is CallRejected ||
            state is CallMissed ||
            state is CallFailure) {
          if (Navigator.canPop(context)) Navigator.pop(context);
        }
      },
      builder: (context, state) {
        final duration = state is CallConnected ? state.durationSeconds : 0;
        final microphoneEnabled = state is CallConnected
            ? state.microphoneEnabled
            : true;
        final cameraEnabled = state is CallConnected
            ? state.cameraEnabled
            : isVideo;

        return Scaffold(
          backgroundColor: const Color(0xFF17231D),
          body: SafeArea(
            child: isVideo
                ? _buildVideoLayout(
                    context,
                    duration,
                    microphoneEnabled,
                    cameraEnabled,
                  )
                : _buildAudioLayout(
                    context,
                    duration,
                    microphoneEnabled,
                    state is CallReconnecting,
                  ),
          ),
        );
      },
    );
  }

  Widget _buildAudioLayout(
    BuildContext context,
    int duration,
    bool microphoneEnabled,
    bool reconnecting,
  ) {
    final participantName = call.callerId == room.localParticipant?.identity
        ? call.receiverName
        : call.callerName;
    final photo = call.callerId == room.localParticipant?.identity
        ? call.receiverPhoto
        : call.callerPhoto;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Spacer(),
        CircleAvatar(
          radius: 58,
          backgroundColor: Colors.white12,
          backgroundImage: photo != null ? NetworkImage(photo) : null,
          child: photo == null
              ? Text(
                  participantName.isEmpty
                      ? '?'
                      : participantName[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
        const SizedBox(height: 24),
        Text(
          participantName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          reconnecting ? 'Reconnecting...' : _formatDuration(duration),
          style: const TextStyle(color: Colors.white70),
        ),
        const Spacer(),
        _buildControls(context, microphoneEnabled, false, false),
      ],
    );
  }

  Widget _buildVideoLayout(
    BuildContext context,
    int duration,
    bool microphoneEnabled,
    bool cameraEnabled,
  ) {
    final remoteTrack = _remoteVideoTrack;
    final localTrack = _localVideoTrack;

    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                color: Colors.black,
                child: remoteTrack != null
                    ? VideoTrackRenderer(remoteTrack, fit: VideoViewFit.cover)
                    : const Center(
                        child: Text(
                          'Waiting for participant video',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
              ),
              Positioned(
                left: 16,
                top: 16,
                right: 16,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _formatDuration(duration),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      call.callerId == room.localParticipant?.identity
                          ? call.receiverName
                          : call.callerName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                width: 120,
                height: 180,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    color: const Color(0xFF26352D),
                    child: localTrack != null && cameraEnabled
                        ? VideoTrackRenderer(
                            localTrack,
                            fit: VideoViewFit.cover,
                          )
                        : const Icon(
                            Icons.videocam_off,
                            color: Colors.white54,
                            size: 36,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildControls(context, microphoneEnabled, true, cameraEnabled),
      ],
    );
  }

  Widget _buildControls(
    BuildContext context,
    bool microphoneEnabled,
    bool showVideoControls,
    bool cameraEnabled,
  ) {
    return Container(
      height: 126,
      alignment: Alignment.topCenter,
      padding: const EdgeInsets.only(top: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _controlButton(
            icon: microphoneEnabled ? Icons.mic : Icons.mic_off,
            label: microphoneEnabled ? 'Mute' : 'Unmute',
            onPressed: () {
              context.read<CallBloc>().add(const ToggleMicrophone());
            },
          ),
          if (showVideoControls) ...[
            _controlButton(
              icon: cameraEnabled ? Icons.videocam : Icons.videocam_off,
              label: cameraEnabled ? 'Camera off' : 'Camera on',
              onPressed: () {
                context.read<CallBloc>().add(const ToggleCamera());
              },
            ),
            _controlButton(
              icon: Icons.cameraswitch,
              label: 'Switch',
              onPressed: () {
                context.read<CallBloc>().add(const SwitchCamera());
              },
            ),
          ],
          _controlButton(
            icon: Icons.call_end,
            label: 'End',
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            onPressed: () {
              context.read<CallBloc>().add(EndCall(call.callId));
            },
          ),
        ],
      ),
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    Color? backgroundColor,
    Color? foregroundColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          mini: true,
          heroTag: label,
          backgroundColor: backgroundColor ?? Colors.white12,
          foregroundColor: foregroundColor ?? Colors.white,
          onPressed: onPressed,
          child: Icon(icon),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}
