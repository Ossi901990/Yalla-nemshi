// lib/screens/badge_leaderboard_screen.dart
import 'package:flutter/material.dart';

import '../models/leaderboard.dart';
import '../services/leaderboard_service.dart';
import '../theme/app_palette.dart';
import '../widgets/leaderboard_row.dart';
import '../widgets/ui/ui_kit.dart';

class BadgeLeaderboardScreen extends StatefulWidget {
  static const routeName = '/badge_leaderboard';

  const BadgeLeaderboardScreen({super.key});

  @override
  State<BadgeLeaderboardScreen> createState() => _BadgeLeaderboardScreenState();
}

class _BadgeLeaderboardScreenState extends State<BadgeLeaderboardScreen> {
  late final LeaderboardService _leaderboardService = LeaderboardService();

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Leaderboard',
      subtitle: 'Most badges earned',
      body: StreamBuilder<List<BadgeLeaderboardEntry>>(
        stream: _leaderboardService.streamGlobalBadgeLeaderboard(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const CenteredMessage(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load the leaderboard",
              text: 'Check your connection and try again.',
            );
          }
          final entries = snapshot.data ?? [];
          if (entries.isEmpty) {
            return const CenteredMessage(
              icon: Icons.emoji_events_rounded,
              title: 'No badges yet',
              text: 'Join or host walks to earn the first badges.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.xxl,
            ),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
            itemBuilder: (context, i) {
              final e = entries[i];
              return LeaderboardRow(
                rank: e.rank,
                name: e.displayName,
                photoUrl: e.photoUrl,
                subtitle: 'Last badge ${relativeDay(e.lastBadgeEarnedAt)}',
                value: '${e.totalBadgesEarned}',
                valueLabel: e.totalBadgesEarned == 1 ? 'badge' : 'badges',
              );
            },
          );
        },
      ),
    );
  }
}
