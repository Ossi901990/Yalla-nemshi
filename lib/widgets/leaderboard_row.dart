// lib/widgets/leaderboard_row.dart
//
// One person in a leaderboard (2026 style). Ranks 1-3 get a medal on a
// lime / blue / coral circle; everyone else shows "#4", "#5", ...
import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'ui/ui_kit.dart';
import 'user_avatar.dart';

class LeaderboardRow extends StatelessWidget {
  const LeaderboardRow({
    super.key,
    required this.rank,
    required this.name,
    required this.subtitle,
    this.photoUrl,
    this.value,
    this.valueLabel,
  });

  final int rank;
  final String name;
  final String subtitle;
  final String? photoUrl;

  /// Big number on the right (e.g. badge count) and its label.
  final String? value;
  final String? valueLabel;

  static const _medals = ['🥇', '🥈', '🥉'];
  static const _medalColors = [
    AppPalette.lime,
    AppPalette.blue,
    AppPalette.coral,
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final top = rank >= 1 && rank <= 3;

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      color: rank == 1 ? p.limeSoft : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: top ? _medalColors[rank - 1] : p.surfaceMuted,
            ),
            child: Text(
              top ? _medals[rank - 1] : '#$rank',
              textScaler: TextScaler.noScaling,
              style: top
                  ? const TextStyle(fontSize: 22)
                  : AppText.body(14, color: p.text, weight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          UserAvatar(radius: 20, name: name, photoUrl: photoUrl),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(
                    15,
                    color: p.text,
                    weight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(13, color: p.textMuted),
                ),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: AppSpace.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value!,
                  textScaler: AppText.headlineScaler(context),
                  style: AppText.display(24, color: p.text),
                ),
                if (valueLabel != null)
                  Text(
                    valueLabel!,
                    style: AppText.body(12, color: p.textMuted),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "today", "3 days ago", "2 weeks ago", ...
String relativeDay(DateTime date, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(date.year, date.month, date.day)).inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 7) return '$days days ago';
  if (days < 30) {
    final weeks = days ~/ 7;
    return '$weeks week${weeks > 1 ? 's' : ''} ago';
  }
  final months = days ~/ 30;
  return '$months month${months > 1 ? 's' : ''} ago';
}

/// Centered icon + title + text, for empty and error states.
class CenteredMessage extends StatelessWidget {
  const CenteredMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpace.page),
      children: [
        const SizedBox(height: AppSpace.xxl),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppPalette.lime,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: AppPalette.ink),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Text(
          title,
          textAlign: TextAlign.center,
          textScaler: AppText.headlineScaler(context),
          style: AppText.display(24, color: p.text),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.body(15, color: p.textMuted),
        ),
      ],
    );
  }
}
