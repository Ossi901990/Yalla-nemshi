// lib/screens/delete_account_screen.dart
//
// Explains what deleting an account does, asks the user to sign in again,
// then runs AccountDeletionService and returns to the login screen.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/account_deletion_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_frame.dart' show AuthError;
import '../widgets/ui/ui_kit.dart';
import 'login_screen.dart';

const _danger = Color(0xFFE5484D);

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key, this.methodOverride});

  /// Tests set this instead of reading Firebase.
  @visibleForTesting
  final ReauthMethod? methodOverride;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _understood = false;
  bool _working = false;
  String? _step;
  String? _error;

  late final ReauthMethod _method =
      widget.methodOverride ??
      AccountDeletionService.methodFor(FirebaseAuth.instance.currentUser!);

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _working = true;
      _error = null;
      _step = 'Checking it’s you';
    });
    try {
      final ok = await AccountDeletionService.reauthenticate(
        password: _password.text,
      );
      if (!ok) {
        setState(() => _working = false);
        return;
      }
      await AccountDeletionService.deleteAccount(
        onStep: (s) {
          if (mounted) setState(() => _step = s);
        },
      );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(LoginScreen.routeName, (route) => false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
    } on FirebaseAuthException catch (e) {
      setState(() {
        _working = false;
        _error = switch (e.code) {
          'wrong-password' ||
          'invalid-credential' => 'That password isn’t right. Try again.',
          'missing-password' => 'Please enter your password.',
          'too-many-requests' => 'Too many tries. Wait a minute and retry.',
          'user-mismatch' =>
            'That’s a different Google account. Use the one you signed in with.',
          'network-request-failed' => 'No connection. Check your internet.',
          _ => 'Couldn’t delete your account (${e.code}). Please try again.',
        };
      });
    } catch (e) {
      setState(() {
        _working = false;
        _error =
            'Something went wrong. Nothing was deleted from your login; '
            'please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    if (_working) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: p.background,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.page),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: AppSpace.lg),
                  Text(
                    'Deleting your account',
                    textAlign: TextAlign.center,
                    textScaler: AppText.headlineScaler(context),
                    style: AppText.display(24, color: p.text),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    _step ?? '',
                    textAlign: TextAlign.center,
                    style: AppText.body(15, color: p.textMuted),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    'Please keep the app open.',
                    textAlign: TextAlign.center,
                    style: AppText.body(13, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget bullet(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: _danger),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(text, style: AppText.body(15, color: p.text)),
          ),
        ],
      ),
    );

    return AppPage(
      title: 'Delete account',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.page,
          AppSpace.xxl,
        ),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This can’t be undone',
                  textScaler: AppText.headlineScaler(context),
                  style: AppText.display(24, color: p.text),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  'Deleting your account permanently removes:',
                  style: AppText.body(15, color: p.textMuted),
                ),
                bullet(
                  Icons.person_off_outlined,
                  'Your profile, photo, stats, badges and starred walks.',
                ),
                bullet(
                  Icons.chat_bubble_outline_rounded,
                  'Your messages in walk chats and direct messages. Others '
                  'will see “Message deleted”.',
                ),
                bullet(
                  Icons.star_outline_rounded,
                  'Reviews you left. Hosts’ ratings update.',
                ),
                bullet(
                  Icons.event_busy_rounded,
                  'Upcoming walks you host are cancelled, and the walkers '
                  'are told. You leave walks you joined.',
                ),
                bullet(
                  Icons.group_off_outlined,
                  'Your friends, friend requests, blocks and recorded routes.',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          CheckboxListTile(
            value: _understood,
            onChanged: (v) => setState(() => _understood = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text('I understand this is permanent'),
          ),
          const SizedBox(height: AppSpace.md),
          if (_method == ReauthMethod.password) ...[
            Text(
              'Enter your password to confirm it’s you.',
              style: AppText.body(14, color: p.textMuted),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              style: AppText.body(16, color: p.text),
              decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
            ),
          ] else
            Text(
              'You’ll be asked to choose your Google account again to '
              'confirm it’s you.',
              style: AppText.body(14, color: p.textMuted),
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.lg),
            AuthError(_error!),
          ],
          const SizedBox(height: AppSpace.xl),
          FilledButton.icon(
            onPressed: _understood ? _delete : null,
            style: FilledButton.styleFrom(
              backgroundColor: _danger,
              foregroundColor: Colors.white,
              disabledBackgroundColor: _danger.withValues(alpha: 0.35),
              disabledForegroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54),
            ),
            icon: const Icon(Icons.delete_forever_rounded),
            label: const Text('Delete my account'),
          ),
          const SizedBox(height: AppSpace.sm),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Keep my account'),
            ),
          ),
        ],
      ),
    );
  }
}
