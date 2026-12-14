import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/call_entity.dart';
import '../../domain/entities/call_status.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';
import '../bloc/call_state.dart';
import 'active_call_page.dart';
import '../widgets/ringing_avatar.dart';

class OutgoingCallPage extends StatefulWidget {
  final CallEntity call;

  const OutgoingCallPage({super.key, required this.call});

  @override
  State<OutgoingCallPage> createState() => _OutgoingCallPageState();
}

class _OutgoingCallPageState extends State<OutgoingCallPage> {
  bool _joiningRequested = false;
  bool _accepted = false;
  late CallEntity _callToJoin;

  @override
  void initState() {
    super.initState();
    _callToJoin = widget.call;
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message)));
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
                      photoUrl: widget.call.receiverPhoto,
                      displayName: widget.call.receiverName,
                    ),
                    const SizedBox(height: 28),
                    Text(
                      widget.call.receiverName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _accepted
                          ? 'Call accepted. Connecting...'
                          : widget.call.isGroupCall
                          ? 'Calling group...'
                          : widget.call.callType == CallType.video
                          ? 'Video calling...'
                          : 'Calling...',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      if (_accepted)
                        FloatingActionButton(
                          heroTag: 'retry_join_call',
                          backgroundColor: const Color(0xFF38A169),
                          foregroundColor: Colors.white,
                          onPressed: _joiningRequested
                              ? null
                              : () {
                                  _joiningRequested = true;
                                  context.read<CallBloc>().add(
                                    JoinCallRoom(call: _callToJoin),
                                  );
                                },
                          child: const Icon(Icons.refresh),
                        ),
                      FloatingActionButton.large(
                        heroTag: 'end_outgoing_call',
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        onPressed: () {
                          context.read<CallBloc>().add(
                            _accepted
                                ? EndCall(widget.call.callId)
                                : CancelCall(widget.call.callId),
                          );
                        },
                        child: const Icon(Icons.call_end),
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
