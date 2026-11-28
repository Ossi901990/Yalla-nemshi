import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/friend_profile.dart';
import '../services/dm_thread_service.dart';
import '../services/friend_profile_service.dart';
import '../services/friends_service.dart';
import 'dm_chat_screen.dart';
import '../widgets/user_avatar.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';

class FriendProfileScreenArgs {
  final String userId;
  final String? displayName;
  final String? photoUrl;

  const FriendProfileScreenArgs({
    required this.userId,
    this.displayName,
    this.photoUrl,
  });
}

class FriendProfileScreen extends StatefulWidget {
  static const routeName = '/friend-profile';

  const FriendProfileScreen({super.key});

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  final FriendsService _friendsService = FriendsService();
  bool _removingFriend = false;
  bool _startingChat = false;

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)?.settings.arguments as FriendProfileScreenArgs?;
    final uid = args?.userId;

    if (uid == null) {
      return const AppPage(
        title: 'Profile',
        body: Center(child: Text('Friend profile unavailable.')),
      );
    }

    final fallbackName = args?.displayName ?? 'Friend profile';

    return AppPage(
      title: fallbackName,
      body: StreamBuilder<FriendProfile?>(
        stream: FriendProfileService.watchProfile(uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final profile = snapshot.data;
          if (profile == null) {
            return _buildEmptyState(fallbackName);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.xxl,
            ),
            children: [
              _buildHeader(context, profile, args),
              const SizedBox(height: AppSpace.xl),
              const SectionHeader(title: 'Stats'),
              _buildStatsGrid(context, profile),
              const SizedBox(height: AppSpace.xl),
              _WalkSummarySection(
                userId: profile.uid,
                title: 'Upcoming walks',
                category: 'upcoming',
                emptyLabel:
                    '${profile.displayName} has no upcoming walks to share.',
              ),
              const SizedBox(height: 24),
              _WalkSummarySection(
                userId: profile.uid,
                title: 'Past walks',
                category: 'past',
                emptyLabel: 'No recent walks yet.',
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(String name) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sentiment_neutral_outlined, size: 48),
            const SizedBox(height: 12),
            Text(
              '$name hasn\'t shared their walks yet.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    FriendProfile profile,
    FriendProfileScreenArgs? args,
  ) {
    final p = AppPalette.of(context);
    final photoUrl = profile.photoUrl ?? args?.photoUrl;
    final bio = (profile.bio ?? '').trim();

    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppPalette.lime, width: 4),
            ),
            child: UserAvatar(
              radius: 48,
              name: profile.displayName,
              photoUrl: photoUrl,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            profile.displayName,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: AppText.headlineScaler(context),
            style: AppText.display(28, color: p.text),
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              bio,
              textAlign: TextAlign.center,
              style: AppText.body(15, color: p.textMuted),
            ),
          ],
          if (profile.lastActiveAt != null) ...[
            const SizedBox(height: AppSpace.sm),
            PillLabel(
              text:
                  'ACTIVE ${DateFormat('d MMM').format(profile.lastActiveAt!).toUpperCase()}',
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            alignment: WrapAlignment.center,
            children: [
              PillButton(
                label: 'Message',
                icon: Icons.chat_bubble_outline_rounded,
                dark: false,
                busy: _startingChat,
                onPressed: _startingChat
                    ? null
                    : () => _startDirectMessage(profile, args),
              ),
              OutlinedButton.icon(
                onPressed: _removingFriend
                    ? null
                    : () => _confirmRemoveFriend(
                        context,
                        profile.uid,
                        profile.displayName,
                      ),
                icon: _removingFriend
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.person_remove_outlined, size: 18),
                label: const Text('Remove friend'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _startDirectMessage(
    FriendProfile profile,
    FriendProfileScreenArgs? args,
  ) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (currentUser == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Please sign in to send messages.')),
      );
      return;
    }

    setState(() => _startingChat = true);
    try {
      final threadId = await DmThreadService.ensureThread(
        currentUid: currentUser.uid,
        friendUid: profile.uid,
        currentDisplayName: currentUser.displayName,
        friendDisplayName: profile.displayName,
        friendPhotoUrl: profile.photoUrl ?? args?.photoUrl,
      );
      if (!mounted) return;
      navigator.pushNamed(
        DmChatScreen.routeName,
        arguments: DmChatScreenArgs(
          threadId: threadId,
          friendUid: profile.uid,
          friendName: profile.displayName,
          friendPhotoUrl: profile.photoUrl ?? args?.photoUrl,
        ),
      );
    } catch (error, stackTrace) {
      final friendlyError = _formatDmError(error);
      debugPrint('Failed to open DM with ${profile.uid}: $error\n$stackTrace');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _startingChat = false);
      }
    }
  }

  String _formatDmError(Object error) {
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return 'Unable to start chat. Please try again.';
      }
      if (error.code == 'unavailable') {
        return 'Connection issue. Check your internet.';
      }
      if (error.code == 'not-found') {
        return 'Chat could not be created. Try again.';
      }
      // Generic Firebase error
      return 'Something went wrong. Please try again.';
    }
    return 'Unable to open chat. Please try again.';
  }

  Widget _buildStatsGrid(BuildContext context, FriendProfile profile) {
    final stats = [
      _FriendStat(
        label: 'Walks hosted',
        value: profile.totalWalksHosted.toString(),
        color: AppPalette.coral,
      ),
      _FriendStat(
        label: 'Walks joined',
        value: profile.totalWalksJoined.toString(),
        color: AppPalette.lime,
      ),
      _FriendStat(
        label: 'Kilometres',
        value: profile.totalDistanceKm.toStringAsFixed(1),
        color: AppPalette.blue,
      ),
      _FriendStat(
        label: 'Minutes on foot',
        value: profile.totalMinutes.toString(),
        color: AppPalette.teal,
      ),
      if (profile.hostRating != null)
        _FriendStat(
          label: 'Host rating',
          value: '★ ${profile.hostRating!.toStringAsFixed(1)}',
          color: AppPalette.peach,
        ),
    ];

    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, c) {
        const gap = AppSpace.md;
        var width = (c.maxWidth - gap) / 2;
        if (width < 130 * scale) width = c.maxWidth;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final stat in stats) SizedBox(width: width, child: stat),
          ],
        );
      },
    );
  }

  Future<void> _confirmRemoveFriend(
    BuildContext context,
    String friendUid,
    String friendName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Remove friend'),
          content: Text('Are you sure you want to remove $friendName?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    if (!context.mounted) return;

    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (currentUid == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Please sign in again.')),
      );
      return;
    }

    setState(() => _removingFriend = true);
    try {
      await _friendsService.removeFriend(currentUid, friendUid);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Removed $friendName from your friends.')),
      );
      navigator.maybePop();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not remove friend: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _removingFriend = false);
      }
    }
  }
}

class _FriendStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _FriendStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: color,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              textScaler: AppText.headlineScaler(context),
              style: AppText.display(32, color: AppPalette.ink),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppText.body(
              14,
              color: AppPalette.ink,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalkSummarySection extends StatelessWidget {
  final String userId;
  final String title;
  final String category;
  final String emptyLabel;

  const _WalkSummarySection({
    required this.userId,
    required this.title,
    required this.category,
    required this.emptyLabel,
  });

  @override
  Widget build(BuildContext context) {
    final limit = category == 'past' ? 8 : 5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title),
        StreamBuilder<List<FriendWalkSummary>>(
          stream: FriendProfileService.watchSummaries(
            userId,
            category: category,
            limit: limit,
          ),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final walks = snapshot.data ?? const <FriendWalkSummary>[];
            if (walks.isEmpty) {
              return AppCard(
                child: Text(
                  emptyLabel,
                  style: AppText.body(
                    15,
                    color: AppPalette.of(context).textMuted,
                  ),
                ),
              );
            }
            return Column(
              children: walks
                  .map(
                    (walk) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _WalkSummaryCard(walk: walk),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _WalkSummaryCard extends StatelessWidget {
  final FriendWalkSummary walk;

  const _WalkSummaryCard({required this.walk});

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('EEE d MMM · HH:mm');
    final start = walk.startTime != null
        ? formatter.format(walk.startTime!)
        : 'TBD';
    final distance = walk.distanceKm != null
        ? '${walk.distanceKm!.toStringAsFixed(1)} km'
        : null;
    final duration = walk.estimatedDurationMinutes != null
        ? '${walk.estimatedDurationMinutes!.round()} min'
        : null;

    final subtitleParts = <String>[start];
    if (walk.meetingPlaceName != null && walk.meetingPlaceName!.isNotEmpty) {
      subtitleParts.add(walk.meetingPlaceName!);
    }
    if (distance != null) subtitleParts.add(distance);
    if (duration != null) subtitleParts.add(duration);

    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: walk.isUpcoming ? AppPalette.lime : p.surfaceMuted,
              shape: BoxShape.circle,
            ),
            child: Icon(
              walk.isUpcoming
                  ? Icons.directions_walk_rounded
                  : Icons.history_rounded,
              color: walk.isUpcoming ? AppPalette.ink : p.text,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  walk.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(
                    15,
                    color: p.text,
                    weight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitleParts.join(' · '),
                  style: AppText.body(13, color: p.textMuted),
                ),
              ],
            ),
          ),
          if (walk.role == 'host') ...[
            const SizedBox(width: AppSpace.sm),
            const PillLabel(text: 'HOST'),
          ],
        ],
      ),
    );
  }
}
