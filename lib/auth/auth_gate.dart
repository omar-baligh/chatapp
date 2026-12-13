import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../features/calls/presentation/bloc/call_bloc.dart';
import '../features/calls/presentation/bloc/call_state.dart';
import '../features/calls/presentation/bloc/call_event.dart';
import '../features/calls/presentation/pages/incoming_call_page.dart';
import '../features/calls/presentation/pages/outgoing_call_page.dart';
import '../pages/main_navigation_page.dart';
import 'login_or_register.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<CallBloc, CallState>(
      listener: (context, state) {
        if (state is IncomingCallRinging) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => IncomingCallPage(call: state.call),
            ),
          );
        } else if (state is OutgoingCallRinging) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OutgoingCallPage(call: state.call),
            ),
          );
        } else if (state is CallFailure && state.call == null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      child: Scaffold(
        body: StreamBuilder(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              return const MainNavigationPage();
            } else {
              context.read<CallBloc>().add(const LeaveCallRoom());
              return const LoginOrRegister();
            }
          },
        ),
      ),
    );
  }
}
