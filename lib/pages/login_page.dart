import 'package:flutter/material.dart';
import '../auth/auth_service.dart';
import '../components/auth_text_field.dart';

class LoginPage extends StatelessWidget {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _pwController = TextEditingController();
  final void Function()? onTap;

  LoginPage({super.key, required this.onTap});

  void login(BuildContext context) async {
    final authService = AuthService();

    try {
      await authService.signInWithEmailPassword(
        _emailController.text,
        _pwController.text,
      );
    } catch (e) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(title: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAF8),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 78, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'loop',
                      style: TextStyle(
                        color: Color(0xFF245A46),
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Text(
                      'Good people.\nGreat conversations.',
                      style: TextStyle(
                        color: Color(0xFF1D332B),
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'A little closer, wherever you are.',
                      style: TextStyle(color: Color(0xFF7B8780), fontSize: 15),
                    ),
                    const SizedBox(height: 40),
                    const _AuthFieldLabel('Email address'),
                    const SizedBox(height: 8),
                    AuthTextField(
                      controller: _emailController,
                      hintText: 'omar@email.com',
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 20),
                    const _AuthFieldLabel('Password'),
                    const SizedBox(height: 8),
                    AuthTextField(
                      controller: _pwController,
                      hintText: '••••••••••••',
                      obscureText: true,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Welcome back. Your people are here.',
                      style: TextStyle(color: Color(0xFF7B8780), fontSize: 13),
                    ),
                    const SizedBox(height: 19),
                    SizedBox(
                      width: double.infinity,
                      height: 57,
                      child: FilledButton(
                        onPressed: () => login(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF245A46),
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Log in'),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          const Text(
                            'New to loop? ',
                            style: TextStyle(color: Color(0xFF7B8780)),
                          ),
                          GestureDetector(
                            onTap: onTap,
                            child: const Text(
                              'Create an account',
                              style: TextStyle(
                                color: Color(0xFF245A46),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'A space for your everyday connections.',
                  style: TextStyle(color: Color(0xFF7B8780), fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthFieldLabel extends StatelessWidget {
  final String text;

  const _AuthFieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFF203A30),
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
