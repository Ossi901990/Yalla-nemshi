// lib/screens/badges_info_screen.dart
import 'package:flutter/material.dart';

import '../config/app_features.dart';
import '../models/profile_badge.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';
import 'badge_leaderboard_screen.dart';
import 'per_badge_leaderboard_screen.dart';

class BadgesInfoScreen extends StatelessWidget {
  final List<ProfileBadge> badges;
  const BadgesInfoScreen({super.key, required this.badges});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final earned = badges.where((b) => b.achieved).length;

    return AppPage(
      title: 'Badges',
      subtitle: '$earned of ${badges.length} earned',
      actions: [
        if (AppFeatures.leaderboards)
          RoundIconButton(
            icon: Icons.leaderboard_rounded,
            tooltip: 'Leaderboard',
            size: 44,
            onTap: () => Navigator.of(
              context,
            ).pushNamed(BadgeLeaderboardScreen.routeName),
          ),
      ],
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.page,
          AppSpace.xxl,
        ),
        itemCount: badges.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
        itemBuilder: (context, i) {
          final b = badges[i];
          return AppCard(
            padding: const EdgeInsets.all(AppSpace.md),
            color: b.achieved ? p.limeSoft : null,
            onTap: AppFeatures.leaderboards
                ? () => Navigator.of(context).pushNamed(
                    PerBadgeLeaderboardScreen.routeName,
                    arguments: {
                      'id': b.id,
                      'title': b.title,
                      'description': b.description,
                    },
                  )
                : null,
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: b.achieved ? AppPalette.lime : p.surfaceMuted,
                  ),
                  child: Icon(
                    b.icon,
                    color: b.achieved ? AppPalette.ink : p.textMuted,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.title,
                        style: AppText.body(
                          15,
                          color: p.text,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        b.description,
                        style: AppText.body(13, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                b.achieved
                    ? const PillLabel(text: 'EARNED')
                    : Icon(Icons.lock_outline_rounded, color: p.textMuted),
              ],
            ),
          );
        },
      ),
    );
  }
}
