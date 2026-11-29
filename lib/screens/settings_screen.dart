// lib/screens/settings_screen.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_features.dart';
import '../models/firestore_user.dart';
import '../services/app_preferences.dart';
import '../services/firestore_user_service.dart';
import '../services/walk_export_service.dart';
import 'delete_account_screen.dart';
import 'safety_tips_screen.dart';
import 'privacy_policy_screen.dart';
import 'terms_screen.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/ui/ui_kit.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.withAccountToggles = true});

  /// The email-digest and leaderboard toggles read Firestore; tests turn
  /// them off.
  @visibleForTesting
  final bool withAccountToggles;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loading = true;

  bool _walkReminders = AppPreferences.walkRemindersFallback;
  bool _nearbyAlerts = AppPreferences.nearbyAlertsFallback;
  bool _pushWalks = AppPreferences.pushWalksFallback;
  bool _pushChat = AppPreferences.pushChatFallback;
  bool _pushUpdates = AppPreferences.pushUpdatesFallback;

  double _defaultDistanceKm = AppPreferences.defaultDistanceKmFallback;
  String _defaultGender = AppPreferences.defaultGenderFallback;

  double _weeklyGoalKmLocal = AppPreferences.weeklyGoalKmFallback;
  bool _monthlyDigestEnabled = false;
  bool _monthlyDigestSaving = false;
  bool _hideFromLeaderboards = false;
  bool _hideFromLeaderboardsSaving = false;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _currentUserId = widget.withAccountToggles
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      _defaultDistanceKm = await AppPreferences.getDefaultDistanceKm();
    } catch (_) {}

    try {
      _defaultGender = await AppPreferences.getDefaultGender();
    } catch (_) {}

    try {
      _walkReminders = await AppPreferences.getWalkRemindersEnabled();
    } catch (_) {}

    try {
      _nearbyAlerts = await AppPreferences.getNearbyAlertsEnabled();
    } catch (_) {}

    try {
      _weeklyGoalKmLocal = await AppPreferences.getWeeklyGoalKm();
    } catch (_) {}

    try {
      _pushWalks = await AppPreferences.getPushWalksEnabled();
    } catch (_) {}

    try {
      _pushChat = await AppPreferences.getPushChatEnabled();
    } catch (_) {}

    try {
      _pushUpdates = await AppPreferences.getPushUpdatesEnabled();
    } catch (_) {}

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _onMonthlyDigestToggle(
    String uid,
    bool nextValue,
    bool fallback,
  ) async {
    setState(() {
      _monthlyDigestSaving = true;
      _monthlyDigestEnabled = nextValue;
    });

    try {
      await FirestoreUserService.setMonthlyDigestEnabled(
        uid: uid,
        enabled: nextValue,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _monthlyDigestEnabled = fallback;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update email digest: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _monthlyDigestSaving = false;
        });
      }
    }
  }

  Future<void> _onHideFromLeaderboardsToggle(
    String uid,
    bool nextValue,
    bool fallback,
  ) async {
    setState(() {
      _hideFromLeaderboardsSaving = true;
      _hideFromLeaderboards = nextValue;
    });

    try {
      await FirestoreUserService.setHideFromLeaderboards(
        uid: uid,
        hide: nextValue,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hideFromLeaderboards = fallback;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update leaderboard privacy: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _hideFromLeaderboardsSaving = false;
        });
      }
    }
  }

  Widget _buildMonthlyDigestTile() {
    final uid = _currentUserId;
    if (uid == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<FirestoreUser?>(
      stream: FirestoreUserService.watchUser(uid),
      builder: (context, snapshot) {
        final serverValue = snapshot.data?.monthlyDigestEnabled ?? false;
        final effectiveValue = _monthlyDigestSaving
            ? _monthlyDigestEnabled
            : serverValue;

        final waitingForData =
            snapshot.connectionState == ConnectionState.waiting &&
            !_monthlyDigestSaving &&
            !snapshot.hasData;
        final disableToggle = waitingForData || _monthlyDigestSaving;

        return SwitchListTile(
          title: const Text('Monthly email digest'),
          subtitle: const Text(
            'Receive a monthly summary of your walks by email',
          ),
          value: effectiveValue,
          onChanged: disableToggle
              ? null
              : (value) => _onMonthlyDigestToggle(uid, value, serverValue),
        );
      },
    );
  }

  Widget _buildHideFromLeaderboardsTile() {
    final uid = _currentUserId;
    if (uid == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<FirestoreUser?>(
      stream: FirestoreUserService.watchUser(uid),
      builder: (context, snapshot) {
        final serverValue = snapshot.data?.hideFromLeaderboards ?? false;
        final effectiveValue = _hideFromLeaderboardsSaving
            ? _hideFromLeaderboards
            : serverValue;

        final waitingForData =
            snapshot.connectionState == ConnectionState.waiting &&
            !_hideFromLeaderboardsSaving &&
            !snapshot.hasData;
        final disableToggle = waitingForData || _hideFromLeaderboardsSaving;

        return SwitchListTile(
          title: const Text('Hide from leaderboards'),
          subtitle: const Text(
            'Don\'t show my achievements on public leaderboards',
          ),
          value: effectiveValue,
          onChanged: disableToggle
              ? null
              : (value) =>
                    _onHideFromLeaderboardsToggle(uid, value, serverValue),
        );
      },
    );
  }

  bool _exporting = false;

  /// Builds the walk-history CSV and opens the share / save sheet.
  Future<void> _downloadMyData() async {
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await WalkExportService.instance.exportHistoryCsv();
      if (saved) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Your walk history was saved.')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't prepare your data. Please try again."),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// One switch row; saves the preference and re-reads all of them.
  Widget _switch({
    required String title,
    required String subtitle,
    required bool value,
    required Future<void> Function(bool) save,
    required void Function(bool) set,
  }) {
    return SwitchListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: (val) async {
        setState(() => set(val));
        await save(val);
        await _bootstrap();
      },
    );
  }

  /// A labelled slider ("Default walk distance ....... 3.5 km").
  Widget _slider({
    required String title,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppText.body(
                    15,
                    color: p.text,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              PillLabel(text: valueLabel),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              tickMarkShape: SliderTickMarkShape.noTickMark,
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              min: min,
              max: max,
              divisions: divisions,
              value: value.clamp(min, max),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chevron() => Icon(
    Icons.chevron_right_rounded,
    color: AppPalette.of(context).textMuted,
  );

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return AppPage(
      title: 'Settings',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.xxl,
              ),
              children: [
                // ===== Appearance =====
                SettingsGroup(
                  title: 'Appearance',
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: ValueListenableBuilder<ThemeMode>(
                        valueListenable: ThemeController.instance.mode,
                        builder: (context, mode, _) => _ThemePicker(
                          mode: mode,
                          onChanged: ThemeController.instance.set,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),

                // ===== Notifications =====
                SettingsGroup(
                  title: 'Notifications',
                  children: [
                    _switch(
                      title: 'Walk reminders',
                      subtitle: 'Notify me before walks I join',
                      value: _walkReminders,
                      set: (v) => _walkReminders = v,
                      save: AppPreferences.setWalkRemindersEnabled,
                    ),
                    _switch(
                      title: 'Nearby walks alerts',
                      subtitle: 'Alert me when a new walk is created nearby',
                      value: _nearbyAlerts,
                      set: (v) => _nearbyAlerts = v,
                      save: AppPreferences.setNearbyAlertsEnabled,
                    ),
                    _switch(
                      title: 'Walk activity',
                      subtitle: 'When someone joins your walks',
                      value: _pushWalks,
                      set: (v) => _pushWalks = v,
                      save: AppPreferences.setPushWalksEnabled,
                    ),
                    _switch(
                      title: 'Chat messages',
                      subtitle: 'New messages in walks I joined',
                      value: _pushChat,
                      set: (v) => _pushChat = v,
                      save: AppPreferences.setPushChatEnabled,
                    ),
                    _switch(
                      title: 'Walk updates',
                      subtitle: 'When walk details change or are cancelled',
                      value: _pushUpdates,
                      set: (v) => _pushUpdates = v,
                      save: AppPreferences.setPushUpdatesEnabled,
                    ),
                    if (_currentUserId != null) _buildMonthlyDigestTile(),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),

                // ===== Walking =====
                SettingsGroup(
                  title: 'Walking',
                  children: [
                    _slider(
                      title: 'Weekly distance goal',
                      valueLabel: '${_weeklyGoalKmLocal.toStringAsFixed(0)} km',
                      value: _weeklyGoalKmLocal,
                      min: 5,
                      max: 60,
                      divisions: 55, // snap 1 km
                      onChanged: (value) async {
                        setState(() => _weeklyGoalKmLocal = value);
                        await AppPreferences.setWeeklyGoalKm(value);
                      },
                    ),
                    _slider(
                      title: 'Default walk distance',
                      valueLabel: '${_defaultDistanceKm.toStringAsFixed(1)} km',
                      value: _defaultDistanceKm,
                      min: 1,
                      max: 10,
                      divisions: 18, // snap 0.5 km
                      onChanged: (value) async {
                        setState(() => _defaultDistanceKm = value);
                        await AppPreferences.setDefaultDistanceKm(value);
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Default group for new walks',
                            style: AppText.body(
                              15,
                              color: p.text,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.sm,
                            children: [
                              for (final g in const [
                                'Mixed',
                                'Women only',
                                'Men only',
                              ])
                                ChoiceChip(
                                  label: Text(g),
                                  selected: _defaultGender == g,
                                  showCheckmark: false,
                                  onSelected: (_) async {
                                    setState(() => _defaultGender = g);
                                    await AppPreferences.setDefaultGender(g);
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),

                // ===== Privacy =====
                if (_currentUserId != null && AppFeatures.leaderboards) ...[
                  SettingsGroup(
                    title: 'Privacy',
                    children: [_buildHideFromLeaderboardsTile()],
                  ),
                  const SizedBox(height: AppSpace.xl),
                ],

                // ===== More =====
                SettingsGroup(
                  title: 'More',
                  children: [
                    ListTile(
                      leading: const Icon(Icons.shield_outlined),
                      title: const Text('Walking safety & tips'),
                      trailing: _chevron(),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SafetyTipsScreen(),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.article_outlined),
                      title: const Text('Terms & privacy policy'),
                      trailing: _chevron(),
                      onTap: () => showModalBottomSheet(
                        context: context,
                        builder: (_) => const _TermsPrivacySheet(),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('About Yalla Nemshi'),
                      subtitle: const Text('Version 1.0.0'),
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: 'Yalla Nemshi',
                        applicationVersion: '1.0.0',
                      ),
                    ),
                  ],
                ),
                if (_currentUserId != null) ...[
                  const SizedBox(height: AppSpace.xl),
                  SettingsGroup(
                    title: 'Account',
                    children: [
                      ListTile(
                        leading: _exporting
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.download_rounded),
                        title: const Text('Download my data'),
                        subtitle: const Text(
                          'Your walk history as a spreadsheet (CSV)',
                        ),
                        onTap: _exporting ? null : _downloadMyData,
                      ),
                      ListTile(
                        leading: const Icon(
                          Icons.delete_forever_rounded,
                          color: Color(0xFFE5484D),
                        ),
                        title: Text(
                          'Delete account',
                          style: AppText.body(
                            15,
                            color: const Color(0xFFE5484D),
                            weight: FontWeight.w700,
                          ),
                        ),
                        subtitle: const Text(
                          'Permanently remove your account and data',
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DeleteAccountScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

/// Light / Dark / System as three equal pills.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.mode, required this.onChanged});

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget option(ThemeMode m, IconData icon, String label) {
      final selected = mode == m;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: Material(
            color: selected ? AppPalette.lime : p.surfaceMuted,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onChanged(m),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    Icon(icon, color: selected ? AppPalette.ink : p.text),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(
                        13,
                        color: selected ? AppPalette.ink : p.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(ThemeMode.light, Icons.light_mode_outlined, 'Light'),
        const SizedBox(width: AppSpace.sm),
        option(ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
        const SizedBox(width: AppSpace.sm),
        option(ThemeMode.system, Icons.settings_suggest_outlined, 'System'),
      ],
    );
  }
}

/// Sheet for choosing between Terms and Privacy Policy.
class _TermsPrivacySheet extends StatelessWidget {
  const _TermsPrivacySheet();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Legal',
              textScaler: AppText.headlineScaler(context),
              style: AppText.display(26, color: p.text),
            ),
            const SizedBox(height: AppSpace.lg),
            PillButton(
              label: 'Privacy Policy',
              expand: true,
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PrivacyPolicyScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpace.md),
            PillButton(
              label: 'Terms of Service',
              expand: true,
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const TermsScreen()));
              },
            ),
            const SizedBox(height: AppSpace.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
