import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_frame.dart';
import '../widgets/ui/ui_kit.dart';

/// Custom exception for timeout errors
class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);

  @override
  String toString() => message;
}

class LoginScreen extends StatefulWidget {
  static const routeName = '/login';

  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  // Late: opening the screen needs no Firebase (tests).
  late final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _isLoading = false;
  String? _errorMessage;
  Future<void> _signInWithGoogle() async {
    try {
      if (kIsWeb) {
        // Web: use Firebase popup (no google_sign_in plugin)
        final googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile'); // ensure name/photo are available

        await _auth.signInWithPopup(googleProvider);

        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/home');
        return;
      }

      // Mobile (Android/iOS): Use google_sign_in plugin
      final GoogleSignIn googleSignIn = GoogleSignIn(
        // Request both email and profile to keep displayName/photoURL populated
        scopes: ['email', 'profile'],
      );

      // Trigger Google Sign-In flow
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        // User cancelled the sign-in
        return;
      }

      // Obtain auth details from the request
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Create a new credential for Firebase
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with the Google credential
      await _auth.signInWithCredential(credential);

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/home');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String errorMessage = 'Google sign-in failed';

      // Provide specific error messages
      if (e.code == 'account-exists-with-different-credential') {
        errorMessage = 'An account already exists with this email.';
      } else if (e.code == 'invalid-credential') {
        errorMessage = 'Invalid credentials. Please try again.';
      } else if (e.message != null) {
        errorMessage = e.message!;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorMessage)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google sign-in failed: ${e.toString()}')),
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    try {
      await _auth
          .signInWithEmailAndPassword(email: email, password: password)
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw TimeoutException(
              'Login request timed out. Please check your internet connection.',
            ),
          );

      if (!mounted) return;

      // ✅ Success → go to home
      Navigator.of(context).pushReplacementNamed('/home');
    } on FirebaseAuthException catch (e) {
      String message = 'Login failed. Please try again.';

      if (e.code == 'user-not-found') {
        message = 'No account found with this email. Please sign up instead.';
      } else if (e.code == 'wrong-password') {
        message =
            'Incorrect password. Please try again or reset your password.';
      } else if (e.code == 'invalid-email') {
        message = 'Please enter a valid email address.';
      } else if (e.code == 'too-many-requests') {
        message = 'Too many failed login attempts. Please try again later.';
      } else if (e.code == 'user-disabled') {
        message = 'This account has been disabled.';
      }

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });
    } on TimeoutException catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage =
            'An unexpected error occurred. Please check your connection and try again.';
        _isLoading = false;
      });
    }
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

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  void _goToForgotPassword() {
    Navigator.of(context).pushNamed('/forgot-password');
  }

  void _goToSignup() {
    Navigator.of(context).pushNamed('/signup');
  }

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      title: 'Welcome back',
      subtitle: 'Log in to find walks and people to walk with.',
      footer: AuthFooterLink(
        text: "Don't have an account?",
        action: 'Sign up',
        onTap: _goToSignup,
      ),
      children: [
        if (_errorMessage != null) ...[
          AuthError(_errorMessage!),
          const SizedBox(height: AppSpace.lg),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                label: 'Email',
                icon: Icons.email_outlined,
                controller: _emailController,
                validator: _validateEmail,
                keyboardType: TextInputType.emailAddress,
                autofill: AutofillHints.email,
              ),
              const SizedBox(height: AppSpace.md),
              _field(
                label: 'Password',
                icon: Icons.lock_outline_rounded,
                controller: _passwordController,
                validator: _validatePassword,
                obscureText: true,
                autofill: AutofillHints.password,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _goToForgotPassword,
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              PillButton(
                label: 'Log in',
                expand: true,
                dark: false,
                busy: _isLoading,
                onPressed: _isLoading ? null : _login,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        const AuthDivider(),
        const SizedBox(height: AppSpace.lg),
        GoogleButton(onPressed: _isLoading ? null : _signInWithGoogle),
      ],
    );
  }

  Widget _field({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    required String? Function(String?)? validator,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    String? autofill,
  }) {
    final p = AppPalette.of(context);
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      enabled: !_isLoading,
      validator: validator,
      autofillHints: autofill == null ? null : [autofill],
      style: AppText.body(16, color: p.text),
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }
}
