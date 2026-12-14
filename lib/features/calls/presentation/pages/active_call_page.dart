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
    return _remoteVideoTrackFor(participant);
  }

  RemoteVideoTrack? _remoteVideoTrackFor(RemoteParticipant participant) {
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
    final participantName = call.isGroupCall
        ? call.receiverName
        : call.callerId == room.localParticipant?.identity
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
          reconnecting
              ? 'Reconnecting...'
              : call.isGroupCall
              ? '${room.remoteParticipants.length + 1} participants · ${_formatDuration(duration)}'
              : _formatDuration(duration),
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
    if (call.isGroupCall) {
      final remoteParticipants = room.remoteParticipants.values.toList();
      final columns = remoteParticipants.length < 2 ? 1 : 2;
      return Column(
        children: [
          Expanded(
            child: GridView.count(
              padding: const EdgeInsets.all(8),
              crossAxisCount: columns,
              children: [
                _buildVideoTile(
                  'You',
                  localTrack != null && cameraEnabled
                      ? VideoTrackRenderer(localTrack, fit: VideoViewFit.cover)
                      : const Icon(
                          Icons.videocam_off,
                          color: Colors.white54,
                          size: 36,
                        ),
                ),
                for (final participant in remoteParticipants)
                  _buildVideoTile(
                    participant.identity,
                    _remoteVideoWidget(participant),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '${call.receiverName} · ${_formatDuration(duration)}',
              style: const TextStyle(color: Colors.white),
            ),
          ),
          _buildControls(context, microphoneEnabled, true, cameraEnabled),
        ],
      );
    }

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
    final isLeavingGroup =
        call.isGroupCall && call.callerId != room.localParticipant?.identity;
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
            label: isLeavingGroup ? 'Leave' : 'End',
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

  Widget _buildVideoTile(String label, Widget media) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: const Color(0xFF26352D),
            child: Center(child: media),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                shadows: [Shadow(blurRadius: 4, color: Colors.black)],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _remoteVideoWidget(RemoteParticipant participant) {
    final track = _remoteVideoTrackFor(participant);
    if (track == null) {
      return const Icon(Icons.person, color: Colors.white54, size: 36);
    }
    return VideoTrackRenderer(track, fit: VideoViewFit.cover);
  }
}
