import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';
import '../bloc/call_state.dart';
import 'active_call_page.dart';
import '../widgets/ringing_avatar.dart';

class IncomingCallPage extends StatefulWidget {
  final CallEntity call;

  const IncomingCallPage({super.key, required this.call});

  @override
  State<IncomingCallPage> createState() => _IncomingCallPageState();
}

class _IncomingCallPageState extends State<IncomingCallPage> {
  bool _joiningRequested = false;
  bool _accepted = false;
  bool _accepting = false;
  late CallEntity _callToJoin;

  @override
  void initState() {
    super.initState();
    _callToJoin = widget.call;
  }

  Future<void> _acceptCall() async {
    if (_accepting || _accepted) return;
    setState(() => _accepting = true);
    try {
      final permissions = widget.call.callType == CallType.video
          ? <Permission>[Permission.microphone, Permission.camera]
          : <Permission>[Permission.microphone];
      final results = await permissions.request();
      if (results.values.any((status) => !status.isGranted)) {
        _showMessage(
          'Microphone${widget.call.callType == CallType.video ? ' and camera' : ''} permission is required to answer.',
        );
        return;
      }
      if (!mounted) return;
      context.read<CallBloc>().add(AcceptCall(widget.call.callId));
    } catch (error) {
      _showMessage('Could not request call permissions: $error');
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CallBloc, CallState>(
      listener: (context, state) {
        if (state is CallConnecting && !_joiningRequested) {
          _accepted = true;
          _callToJoin = state.call;
          _joiningRequested = true;
          context.read<CallBloc>().add(JoinCallRoom(call: state.call));
        } else if (state is CallConnected) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  ActiveCallPage(call: state.call, room: state.room),
            ),
          );
        } else if (state is CallEnded ||
            state is CallRejected ||
            state is CallMissed) {
          if (Navigator.canPop(context)) Navigator.pop(context);
        } else if (state is CallFailure) {
          _joiningRequested = false;
          _accepted = state.call?.status == CallStatus.accepted;
          if (_accepted && state.call != null) {
            _callToJoin = state.call!;
          }
          _showMessage(state.message);
          setState(() {});
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF17231D),
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RingingAvatar(
                      photoUrl: widget.call.callerPhoto,
                      displayName: widget.call.callerName,
                    ),
                    const SizedBox(height: 28),
                    Text(
                      widget.call.callerName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.call.callType == CallType.video
                          ? widget.call.isGroupCall
                                ? 'Incoming group video call · ${widget.call.receiverName}'
                                : 'Incoming video call'
                          : widget.call.isGroupCall
                          ? 'Incoming group audio call · ${widget.call.receiverName}'
                          : 'Incoming audio call',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(48, 24, 48, 48),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      FloatingActionButton(
                        heroTag: 'reject_call',
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        onPressed: () {
                          context.read<CallBloc>().add(
                            _accepted
                                ? EndCall(widget.call.callId)
                                : RejectCall(widget.call.callId),
                          );
                        },
                        child: const Icon(Icons.call_end),
                      ),
                      FloatingActionButton(
                        heroTag: 'accept_call',
                        backgroundColor: const Color(0xFF38A169),
                        foregroundColor: Colors.white,
                        onPressed: _accepting
                            ? null
                            : _accepted
                            ? () {
                                _joiningRequested = true;
                                context.read<CallBloc>().add(
                                  JoinCallRoom(call: _callToJoin),
                                );
                              }
                            : _acceptCall,
                        child: _accepting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(_accepted ? Icons.refresh : Icons.call),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
