import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_user_service.dart';
import '../services/crash_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_frame.dart';
import '../widgets/ui/ui_kit.dart';

class SignupScreen extends StatefulWidget {
  static const routeName = '/signup';

  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  // Late: opening the screen needs no Firebase (tests).
  late final FirebaseAuth _auth = FirebaseAuth.instance;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirm = _confirmController.text.trim();

    if (name.isEmpty || email.isEmpty || password.isEmpty || confirm.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields.')),
      );
      return;
    }

    if (password != confirm) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Passwords do not match.')));
      return;
    }

    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await cred.user?.updateDisplayName(name);

      // ✅ Send email verification before allowing full access
      if (cred.user != null && !cred.user!.emailVerified) {
        try {
          await cred.user!.sendEmailVerification();
          debugPrint('✅ Verification email sent');
        } catch (e) {
          debugPrint('⚠️ Failed to send verification email: $e');
          // Continue anyway - user can request resend later
        }
      }

      // ✅ Create user profile in Firestore (with error handling)
      if (cred.user != null) {
        try {
          await FirestoreUserService.createUser(
            uid: cred.user!.uid,
            displayName: name,
          );
          debugPrint('✅ Firestore user created successfully');
        } catch (firestoreError) {
          debugPrint('❌ Firestore creation error: $firestoreError');
          CrashService.recordError(
            firestoreError,
            StackTrace.current,
            reason: 'Failed to create Firestore user on signup',
          );

          // Don't block signup even if Firestore fails
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Account created but profile sync failed. Please retry profile setup.',
              ),
              duration: Duration(seconds: 3),
            ),
          );
        }
      }

      // ✅ Show verification notice before proceeding
      if (!mounted) return;

      if (cred.user != null && !cred.user!.emailVerified) {
        // Show dialog explaining email verification
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Verify Your Email'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('We sent a verification link to:'),
                const SizedBox(height: 8),
                Text(
                  email,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Please check your inbox and click the link to verify your email address.',
                ),
                const SizedBox(height: 8),
                const Text(
                  'You can use the app with limited features until verified.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
      }

      // ✅ Success → go to home (user can use app but with limitations)
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/home');
    } on FirebaseAuthException catch (e) {
      // Show full error while we debug
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sign up failed: [${e.code}] ${e.message ?? ''}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('An unexpected error occurred. Please try again.'),
          ),
        );
      }
    }
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacementNamed('/login');
  }

  bool _busy = false;

  /// Disables the button and shows a spinner while the account is created.
  Future<void> _registerOnce() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _register();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      title: 'Create your account',
      subtitle: 'Join walks near you, or start your own.',
      showBack: Navigator.of(context).canPop(),
      footer: AuthFooterLink(
        text: 'Already have an account?',
        action: 'Log in',
        onTap: _goToLogin,
      ),
      children: [
        _field(
          label: 'Full name',
          icon: Icons.person_outline_rounded,
          controller: _nameController,
          capitalization: TextCapitalization.words,
          autofill: AutofillHints.name,
        ),
        const SizedBox(height: AppSpace.md),
        _field(
          label: 'Email',
          icon: Icons.email_outlined,
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autofill: AutofillHints.email,
        ),
        const SizedBox(height: AppSpace.md),
        _field(
          label: 'Password',
          icon: Icons.lock_outline_rounded,
          controller: _passwordController,
          obscureText: true,
          autofill: AutofillHints.newPassword,
        ),
        const SizedBox(height: AppSpace.md),
        _field(
          label: 'Confirm password',
          icon: Icons.lock_outline_rounded,
          controller: _confirmController,
          obscureText: true,
          autofill: AutofillHints.newPassword,
        ),
        const SizedBox(height: AppSpace.xl),
        PillButton(
          label: 'Create account',
          expand: true,
          dark: false,
          busy: _busy,
          onPressed: _busy ? null : _registerOnce,
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    String? autofill,
  }) {
    final p = AppPalette.of(context);
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      enabled: !_busy,
      autofillHints: autofill == null ? null : [autofill],
      style: AppText.body(16, color: p.text),
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }
}
