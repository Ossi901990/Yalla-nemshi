import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/crash_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_frame.dart';
import '../widgets/ui/ui_kit.dart';

class ForgotPasswordScreen extends StatefulWidget {
  static const routeName = '/forgot-password';

  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _emailSent = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!emailRegex.hasMatch(value)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  Future<void> _sendPasswordReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: _emailController.text.trim())
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw TimeoutException(
              'Password reset request timed out. Please check your internet connection.',
            ),
          );

      setState(() {
        _emailSent = true;
        _isLoading = false;
      });

      CrashService.log(
        'Password reset email sent to: ${_emailController.text}',
      );

      // Show success snackbar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Password reset link sent to ${_emailController.text}',
              style: const TextStyle(fontFamily: 'Inter', color: Colors.white),
            ),
            backgroundColor: const Color(0xFF00D97E),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Failed to send password reset email';

      if (e.code == 'user-not-found') {
        message = 'No account found with this email address';
      } else if (e.code == 'invalid-email') {
        message = 'Invalid email address';
      } else if (e.code == 'too-many-requests') {
        message = 'Too many requests. Please try again later';
      }

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });

      CrashService.recordError(
        e,
        StackTrace.current,
        reason: 'ForgotPasswordScreen._sendPasswordReset',
      );
    } on TimeoutException catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });

      CrashService.recordError(
        e,
        StackTrace.current,
        reason: 'ForgotPasswordScreen._sendPasswordReset (timeout)',
      );
    } catch (e) {
      setState(() {
        _errorMessage = 'An unexpected error occurred. Please try again.';
        _isLoading = false;
      });

      CrashService.recordError(
        e,
        StackTrace.current,
        reason: 'ForgotPasswordScreen._sendPasswordReset (generic)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    if (_emailSent) {
      return AuthFrame(
        title: 'Check your email',
        subtitle: 'The reset link is on its way.',
        showBack: true,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppPalette.lime,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_read_rounded,
                size: 34,
                color: AppPalette.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            'We sent a password reset link to',
            textAlign: TextAlign.center,
            style: AppText.body(15, color: p.textMuted),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            _emailController.text.trim(),
            textAlign: TextAlign.center,
            style: AppText.body(16, color: p.text, weight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Open it and follow the link to choose a new password. '
            'It expires in 1 hour. Check your spam folder if you '
            "don't see it.",
            textAlign: TextAlign.center,
            style: AppText.body(14, color: p.textMuted),
          ),
          const SizedBox(height: AppSpace.xl),
          PillButton(
            label: 'Back to log in',
            expand: true,
            dark: false,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }

    return AuthFrame(
      title: 'Forgot your password?',
      subtitle: "Enter your email and we'll send you a link to reset it.",
      showBack: true,
      children: [
        if (_errorMessage != null) ...[
          AuthError(_errorMessage!),
          const SizedBox(height: AppSpace.lg),
        ],
        Form(
          key: _formKey,
          child: TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            enabled: !_isLoading,
            validator: _validateEmail,
            style: AppText.body(16, color: p.text),
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            onFieldSubmitted: (_) => _sendPasswordReset(),
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        PillButton(
          label: 'Send reset link',
          expand: true,
          dark: false,
          busy: _isLoading,
          onPressed: _isLoading ? null : _sendPasswordReset,
        ),
      ],
    );
  }
}

class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);

  @override
  String toString() => message;
}
