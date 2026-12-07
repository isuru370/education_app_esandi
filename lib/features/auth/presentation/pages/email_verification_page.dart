import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/auth_session.dart';
import '../bloc/auth_bloc/auth_bloc.dart';

class EmailVerificationPage extends StatefulWidget {
  const EmailVerificationPage({super.key});

  @override
  State<EmailVerificationPage> createState() => _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<EmailVerificationPage> {
  static const int _resendCooldownSeconds = 60;

  bool _isChecking = false;
  int _resendSecondsLeft = 0;
  Timer? _resendTimer;

  String? get _email =>
      AuthSession.instance.user?.email ??
      FirebaseAuth.instance.currentUser?.email;

  @override
  void initState() {
    super.initState();
    // A verification email was just sent on register/login, so start with
    // the cooldown running (M10).
    _startResendCooldown(fromInitState: true);
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    super.dispose();
  }

  void _startResendCooldown({bool fromInitState = false}) {
    _resendTimer?.cancel();
    if (fromInitState) {
      // setState() is not allowed inside initState().
      _resendSecondsLeft = _resendCooldownSeconds;
    } else {
      setState(() => _resendSecondsLeft = _resendCooldownSeconds);
    }
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendSecondsLeft--;
        if (_resendSecondsLeft <= 0) {
          _resendSecondsLeft = 0;
          timer.cancel();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF8FAFC), Color(0xFFE2E8F0), Color(0xFFDBEAFE)],
          ),
        ),
        child: SafeArea(
          child: BlocConsumer<AuthBloc, AuthState>(
            listener: (context, state) {
              if (state is! AuthBlocLoading && _isChecking && mounted) {
                setState(() => _isChecking = false);
              }

              if (state is AuthBlocFailure) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Colors.red,
                  ),
                );
              }

              if (state is AuthEmailVerificationSent) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Colors.green,
                  ),
                );
              }

              if (state is AuthAuthenticated) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Email verified successfully!'),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Colors.green,
                  ),
                );
                context.go(AppRoutes.dashboard);
              }

              if (state is AuthUnauthenticated) {
                context.go(AppRoutes.login);
              }
            },
            builder: (context, state) {
              final isLoading = state is AuthBlocLoading;

              return Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Icon
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.email_outlined,
                        size: 80,
                        color: Color(0xFF2563EB),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Title
                    const Text(
                      'Verify Your Email',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Description
                    Text(
                      'We\'ve sent a verification email to your inbox.\nPlease click the link in the email to verify your account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        height: 1.6,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Email hint
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.mail_outline,
                            size: 20,
                            color: Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _email ?? 'Check your email inbox',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Verify Button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: isLoading || _isChecking
                              ? null
                              : () {
                                  setState(() => _isChecking = true);
                                  context.read<AuthBloc>().add(
                                    const VerifyEmailSubmitted(),
                                  );
                                  // Safety net – the listener normally resets it.
                                  Future.delayed(
                                    const Duration(seconds: 10),
                                    () {
                                      if (mounted && _isChecking) {
                                        setState(() => _isChecking = false);
                                      }
                                    },
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            disabledBackgroundColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: isLoading || _isChecking
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'I\'ve Verified My Email',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Resend Button
                    TextButton(
                      onPressed: isLoading || _resendSecondsLeft > 0
                          ? null
                          : () {
                              context.read<AuthBloc>().add(
                                const ResendVerificationEmail(),
                              );
                              _startResendCooldown();
                            },
                      child: Text(
                        _resendSecondsLeft > 0
                            ? 'Resend email in ${_resendSecondsLeft}s'
                            : 'Resend Verification Email',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isLoading || _resendSecondsLeft > 0
                              ? Colors.grey.shade400
                              : const Color(0xFF2563EB),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Logout Button
                    TextButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              // C6: sign out; the listener / router then
                              // shows Login once AuthUnauthenticated arrives.
                              context.read<AuthBloc>().add(
                                const LogoutSubmitted(),
                              );
                            },
                      child: Text(
                        'Back to Login',
                        style: TextStyle(
                          color: isLoading
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
