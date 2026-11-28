// lib/widgets/auth_frame.dart
//
// Shared frame for Log in, Sign up and Forgot password (2026 style): the
// brand on a dark ink page, then the form in a rounded card that follows the
// light/dark theme.
import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'ui/ui_kit.dart';

class AuthFrame extends StatelessWidget {
  const AuthFrame({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
    this.footer,
  });

  final String title;
  final String subtitle;

  /// Form content inside the card.
  final List<Widget> children;
  final bool showBack;

  /// Under the card, e.g. "Don't have an account? Sign up".
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.ink,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.lg,
              AppSpace.page,
              AppSpace.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showBack)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RoundIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        size: 44,
                        background: Colors.white.withValues(alpha: 0.08),
                        foreground: Colors.white,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  const SizedBox(height: AppSpace.lg),
                  const _Brand(),
                  const SizedBox(height: AppSpace.xl),
                  Text(
                    title,
                    textScaler: AppText.headlineScaler(context),
                    style: AppText.display(34, color: Colors.white),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    subtitle,
                    style: AppText.body(
                      15,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  AppCard(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: AppSpace.lg),
                    footer!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lime circle with a walker + the app name.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: const BoxDecoration(
            color: AppPalette.lime,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.directions_walk_rounded,
            color: AppPalette.ink,
            size: 30,
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Flexible(
          child: Text(
            'Yalla Nemshi',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: AppText.headlineScaler(context),
            style: AppText.display(24, color: AppPalette.lime),
          ),
        ),
      ],
    );
  }
}

/// Red message box for sign-in errors.
class AuthError extends StatelessWidget {
  const AuthError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFE5484D);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: red.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: red, size: 20),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(
              message,
              style: AppText.body(14, color: red, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// "──── or ────"
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, this.text = 'or'});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          child: Text(text, style: AppText.body(13, color: p.textMuted)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Full-width "Continue with Google" button.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed, this.label});
  final VoidCallback? onPressed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
      label: Text(label ?? 'Continue with Google'),
    );
  }
}

/// "Don't have an account? Sign up" under the card.
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.text,
    required this.action,
    required this.onTap,
  });

  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          text,
          style: AppText.body(15, color: Colors.white.withValues(alpha: 0.75)),
        ),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(foregroundColor: AppPalette.lime),
          child: Text(action),
        ),
      ],
    );
  }
}
