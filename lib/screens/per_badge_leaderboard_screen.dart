// lib/screens/per_badge_leaderboard_screen.dart
import 'package:flutter/material.dart';

import '../models/leaderboard.dart';
import '../services/leaderboard_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/leaderboard_row.dart';
import '../widgets/ui/ui_kit.dart';

class PerBadgeLeaderboardScreen extends StatefulWidget {
  static const routeName = '/per_badge_leaderboard';

  /// `id`, `title` and `description` of the badge.
  final Map<String, dynamic> badgeData;

  const PerBadgeLeaderboardScreen({super.key, required this.badgeData});

  @override
  State<PerBadgeLeaderboardScreen> createState() =>
      _PerBadgeLeaderboardScreenState();
}

class _PerBadgeLeaderboardScreenState extends State<PerBadgeLeaderboardScreen> {
  late final LeaderboardService _leaderboardService = LeaderboardService();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final title = '${widget.badgeData['title'] ?? 'Badge'}';
    final description = '${widget.badgeData['description'] ?? ''}';

    final header = AppCard(
      color: AppPalette.lime,
      child: Row(
        children: [
          const Text('🎖️', style: TextStyle(fontSize: 34)),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textScaler: AppText.headlineScaler(context),
                  style: AppText.display(22, color: AppPalette.ink),
                ),
                if (description.isNotEmpty)
                  Text(
                    description,
                    style: AppText.body(14, color: AppPalette.ink),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return AppPage(
      title: 'Who earned it',
      body: StreamBuilder<List<PerBadgeLeaderboardEntry>>(
        stream: _leaderboardService.streamPerBadgeLeaderboard(
          widget.badgeData['id'],
        ),
        builder: (context, snapshot) {
          final entries = snapshot.data ?? const <PerBadgeLeaderboardEntry>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.xxl,
            ),
            children: [
              header,
              const SizedBox(height: AppSpace.lg),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(AppSpace.xl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snapshot.hasError)
                Text(
                  "Couldn't load who earned this badge. Check your connection.",
                  textAlign: TextAlign.center,
                  style: AppText.body(15, color: p.textMuted),
                )
              else if (entries.isEmpty)
                Text(
                  'No one has earned this badge yet. Be the first!',
                  textAlign: TextAlign.center,
                  style: AppText.body(15, color: p.textMuted),
                )
              else
                for (final e in entries) ...[
                  LeaderboardRow(
                    rank: e.rank,
                    name: e.displayName,
                    photoUrl: e.photoUrl,
                    subtitle: 'Earned ${relativeDay(e.earnedAt)}',
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
            ],
          );
        },
      ),
    );
  }
}
