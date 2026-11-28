import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_notification.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';
import '../services/notification_service.dart';
import '../services/notification_storage.dart';
import '../services/walk_control_service.dart';
import 'dm_chat_screen.dart';
import 'friend_profile_screen.dart';
import 'analytics_screen.dart';
import 'active_walk_screen.dart';
import 'review_walk_screen.dart';

class NotificationsScreen extends StatefulWidget {
  static const String routeName = '/notifications';

  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _loading = true);
    try {
      final notifications = await NotificationStorage.getNotifications();
      if (mounted) {
        setState(() {
          _notifications = notifications;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load notifications: $e')),
        );
      }
    }
  }

  Future<void> _markAsRead(AppNotification notification) async {
    if (notification.isRead) return;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await NotificationService.instance.markAsRead(
          user.uid,
          notification.id,
        );
        final updatedNotification = notification.copyWith(isRead: true);
        await NotificationStorage.update(updatedNotification);
        if (mounted) {
          setState(() {
            final index = _notifications.indexWhere(
              (n) => n.id == notification.id,
            );
            if (index != -1) {
              _notifications[index] = notification.copyWith(isRead: true);
            }
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to mark as read: $e')));
      }
    }
  }

  Future<bool> _deleteNotification(AppNotification notification) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await NotificationService.instance.deleteNotification(
          user.uid,
          notification.id,
        );
        await NotificationStorage.deleteById(notification.id);

        if (mounted) {
          setState(() {
            _notifications.removeWhere((n) => n.id == notification.id);
          });
        }
        return true;
      }
      return false;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete notification: $e')),
        );
      }
      return false;
    }
  }

  Future<void> _markAllRead() async {
    try {
      await NotificationStorage.markAllRead();
      if (mounted) {
        setState(() {
          _notifications = _notifications
              .map((n) => n.copyWith(isRead: true))
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to mark all as read: $e')),
        );
      }
    }
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all notifications?'),
        content: const Text(
          'Are you sure you want to delete all notifications?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) {
          await NotificationService.instance.deleteAllNotifications(uid);
        }
        await NotificationStorage.clearNotifications();
        if (mounted) {
          setState(() => _notifications.clear());
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to clear notifications: $e')),
          );
        }
      }
    }
  }

  Future<void> _handleNotificationTap(AppNotification notification) async {
    _markAsRead(notification);

    debugPrint('🔔 Notification tapped: type=${notification.type}');
    debugPrint(
      '🔔   userId=${notification.userId}, threadId=${notification.threadId}',
    );
    debugPrint('🔔   data=${notification.data}');

    // Navigate based on notification type
    switch (notification.type) {
      // Walk-related notifications → event details or walks screen
      case NotificationType.walkStarting:
        if (notification.walkId != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ActiveWalkScreen(walkId: notification.walkId!),
            ),
          );
        }
        break;
      case NotificationType.walkJoined:
      case NotificationType.walkLeft:
      case NotificationType.walkInterested:
      case NotificationType.walkFull:
      case NotificationType.participantConfirmed:
      case NotificationType.participantDeclined:
      case NotificationType.walkReviewed:
      case NotificationType.walkCancelled:
      case NotificationType.walkRescheduled:
      case NotificationType.walkLocationChanged:
      case NotificationType.walkReminder:
      case NotificationType.walkHostLeft:
      case NotificationType.nearbyWalk:
      case NotificationType.suggestedWalk:
        // Navigate to walk details via named route using walkId
        if (notification.walkId != null) {
          Navigator.pushNamed(
            context,
            '/walk-details',
            arguments: notification.walkId,
          );
        }
        break;
      case NotificationType.walkEnded:
        if (notification.walkId != null) {
          final walk = await WalkControlService().getWalk(notification.walkId!);
          if (!mounted) return;
          final currentUid = FirebaseAuth.instance.currentUser?.uid;
          final isParticipant =
              walk != null &&
              currentUid != null &&
              currentUid != walk.hostUid &&
              (walk.joinedUserUids.contains(currentUid) ||
                  walk.participantStates.containsKey(currentUid));
          if (isParticipant) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ReviewWalkScreen(walk: walk)),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Unable to load walk')),
            );
          }
        }
        break;

      // Message notifications → DM chat
      case NotificationType.dmMessage:
        debugPrint(
          '🔔 dmMessage - userId: ${notification.userId}, threadId: ${notification.threadId}',
        );
        if (notification.userId != null && notification.threadId != null) {
          debugPrint('🔔 Navigating to DM chat...');
          Navigator.pushNamed(
            context,
            DmChatScreen.routeName,
            arguments: DmChatScreenArgs(
              friendUid: notification.userId!,
              friendName: notification.data?['friendName'] as String? ?? 'User',
              friendPhotoUrl: notification.data?['friendPhotoUrl'] as String?,
              threadId: notification.threadId!,
            ),
          );
        } else {
          debugPrint('🔔 Missing userId or threadId - cannot navigate');
        }
        break;

      case NotificationType.walkChatMessage:
      case NotificationType.hostAnnouncement:
      case NotificationType.mentioned:
        if (notification.walkId != null) {
          Navigator.pushNamed(
            context,
            '/walk-chat',
            arguments: notification.walkId,
          );
        }
        break;

      // Friend notifications → profile screen
      case NotificationType.friendRequest:
      case NotificationType.friendAccepted:
      case NotificationType.friendJoinedWalk:
      case NotificationType.friendHosting:
      case NotificationType.friendMilestone:
      case NotificationType.friendBadge:
        if (notification.userId != null) {
          Navigator.pushNamed(
            context,
            FriendProfileScreen.routeName,
            arguments: {'friendId': notification.userId},
          );
        }
        break;

      // Achievement notifications → analytics screen
      case NotificationType.milestoneReached:
      case NotificationType.badgeEarned:
      case NotificationType.streakMilestone:
      case NotificationType.goalAchieved:
      case NotificationType.monthlySummary:
      case NotificationType.leaderboardUpdate:
      case NotificationType.personalRecord:
      case NotificationType.weeklyDigest:
      case NotificationType.monthlyAchievements:
        Navigator.pushNamed(context, AnalyticsScreen.routeName);
        break;

      // Safety and system notifications → just mark as read
      case NotificationType.weatherAlert:
      case NotificationType.safetyCheckIn:
      case NotificationType.emergencyAlert:
      case NotificationType.appUpdate:
      case NotificationType.newFeature:
      case NotificationType.accountSecurity:
      case NotificationType.inactiveReminder:
      case NotificationType.missedGoal:
        // Just mark as read, no navigation needed
        break;

      case NotificationType.systemMaintenance:
        // TEMPORARY: Check if this is actually a DM notification with wrong type
        if (notification.threadId != null ||
            notification.data?['threadId'] != null) {
          final threadId =
              notification.threadId ??
              notification.data?['threadId'] as String?;
          final senderId =
              notification.userId ?? notification.data?['senderId'] as String?;
          final senderName =
              notification.data?['senderName'] as String? ?? 'User';
          final senderPhotoUrl =
              notification.data?['senderPhotoUrl'] as String?;

          if (threadId != null && senderId != null) {
            debugPrint(
              '🔔 systemMaintenance with DM data - treating as DM message',
            );
            debugPrint('🔔   threadId: $threadId, senderId: $senderId');
            Navigator.pushNamed(
              context,
              DmChatScreen.routeName,
              arguments: DmChatScreenArgs(
                friendUid: senderId,
                friendName: senderName,
                friendPhotoUrl: senderPhotoUrl,
                threadId: threadId,
              ),
            );
          } else {
            debugPrint(
              '🔔 systemMaintenance missing required data: threadId=$threadId, senderId=$senderId',
            );
          }
        }
        break;
    }
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final unreadCount = _notifications.where((n) => !n.isRead).length;

    return AppPage(
      title: 'Notifications',
      subtitle: unreadCount == 0 ? null : '$unreadCount unread',
      actions: [
        if (_notifications.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_horiz_rounded, color: p.text),
            onSelected: (value) {
              if (value == 'mark_all_read') {
                _markAllRead();
              } else if (value == 'clear_all') {
                _clearAll();
              }
            },
            itemBuilder: (context) => [
              if (unreadCount > 0)
                const PopupMenuItem(
                  value: 'mark_all_read',
                  child: Text('Mark all as read'),
                ),
              const PopupMenuItem(
                value: 'clear_all',
                child: Text('Clear all', style: TextStyle(color: _danger)),
              ),
            ],
          ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: _notifications.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.page,
                        AppSpace.sm,
                        AppSpace.page,
                        AppSpace.xxl,
                      ),
                      itemCount: _notifications.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpace.sm),
                      itemBuilder: (context, index) =>
                          _buildNotificationItem(_notifications[index]),
                    ),
            ),
    );
  }

  Widget _buildEmptyState() {
    final p = AppPalette.of(context);
    // Scrollable so pull-to-refresh still works when empty.
    return LayoutBuilder(
      builder: (context, c) => ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: c.maxHeight - AppSpace.page * 2,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: AppPalette.lime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      size: 34,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    "You're all caught up",
                    textAlign: TextAlign.center,
                    textScaler: AppText.headlineScaler(context),
                    style: AppText.display(26, color: p.text),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    'Walk updates, messages and friend requests show up here.',
                    textAlign: TextAlign.center,
                    style: AppText.body(15, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Icon and colour by kind: walks lime, messages blue, people coral,
  /// achievements lime, safety coral, the rest neutral.
  static (IconData, Color?) _kind(NotificationType t) => switch (t) {
    NotificationType.dmMessage ||
    NotificationType.walkChatMessage ||
    NotificationType.hostAnnouncement ||
    NotificationType.mentioned => (Icons.chat_bubble_rounded, AppPalette.blue),
    NotificationType.friendRequest ||
    NotificationType.friendAccepted ||
    NotificationType.friendJoinedWalk ||
    NotificationType.friendHosting ||
    NotificationType.friendMilestone ||
    NotificationType.friendBadge => (Icons.person_rounded, AppPalette.coral),
    NotificationType.milestoneReached ||
    NotificationType.badgeEarned ||
    NotificationType.streakMilestone ||
    NotificationType.goalAchieved ||
    NotificationType.monthlySummary ||
    NotificationType.leaderboardUpdate ||
    NotificationType.personalRecord ||
    NotificationType.weeklyDigest ||
    NotificationType.monthlyAchievements => (
      Icons.emoji_events_rounded,
      AppPalette.lime,
    ),
    NotificationType.walkCancelled ||
    NotificationType.walkHostLeft ||
    NotificationType.weatherAlert ||
    NotificationType.safetyCheckIn ||
    NotificationType.emergencyAlert ||
    NotificationType.accountSecurity => (
      Icons.warning_amber_rounded,
      AppPalette.coral,
    ),
    NotificationType.appUpdate ||
    NotificationType.newFeature ||
    NotificationType.systemMaintenance ||
    NotificationType.inactiveReminder ||
    NotificationType.missedGoal => (Icons.notifications_rounded, null),
    _ => (Icons.directions_walk_rounded, AppPalette.lime),
  };

  Widget _buildNotificationItem(AppNotification notification) {
    final p = AppPalette.of(context);
    final (icon, color) = _kind(notification.type);
    final unread = !notification.isRead;

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _deleteNotification(notification),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: _danger,
          borderRadius: BorderRadius.circular(AppSpace.radiusCard),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: AppCard(
        color: unread ? p.limeSoft : null,
        padding: const EdgeInsets.all(AppSpace.lg),
        onTap: () => _handleNotificationTap(notification),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color ?? p.surfaceMuted,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 22,
                color: color == null ? p.text : AppPalette.ink,
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: AppText.body(
                      15,
                      color: p.text,
                      weight: unread ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.message,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(14, color: p.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatTime(notification.timestamp),
                    style: AppText.body(
                      12,
                      color: p.textMuted,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (unread)
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(left: AppSpace.sm, top: 4),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppPalette.coral,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

const _danger = Color(0xFFE5484D);
