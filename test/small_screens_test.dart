// Smaller screens (2026 redesign): each must lay out on every common phone
// size, text-size setting and theme.
//
// Screenshots: `flutter test test/small_screens_test.dart --update-goldens`.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yalla_nemshi/models/app_notification.dart';
import 'package:yalla_nemshi/models/profile_badge.dart';
import 'package:yalla_nemshi/screens/badges_info_screen.dart';
import 'package:yalla_nemshi/screens/delete_account_screen.dart';
import 'package:yalla_nemshi/services/account_deletion_service.dart';
import 'package:yalla_nemshi/screens/privacy_policy_screen.dart';
import 'package:yalla_nemshi/screens/safety_tips_screen.dart';
import 'package:yalla_nemshi/screens/terms_screen.dart';
import 'package:yalla_nemshi/widgets/leaderboard_row.dart';
import 'package:yalla_nemshi/widgets/ui/ui_kit.dart';
import 'package:yalla_nemshi/models/user_profile.dart';
import 'package:yalla_nemshi/models/walk_event.dart';
import 'package:yalla_nemshi/screens/review_walk_screen.dart';
import 'package:yalla_nemshi/screens/edit_profile_screen.dart';
import 'package:yalla_nemshi/screens/forgot_password_screen.dart';
import 'package:yalla_nemshi/screens/friend_search_screen.dart';
import 'package:yalla_nemshi/screens/login_screen.dart';
import 'package:yalla_nemshi/screens/notifications_screen.dart';
import 'package:yalla_nemshi/screens/settings_screen.dart';
import 'package:yalla_nemshi/screens/signup_screen.dart';
import 'package:yalla_nemshi/services/notification_storage.dart';

import 'support/layout_kit.dart';

final _now = DateTime.now();

List<AppNotification> _sampleNotifications() => [
  AppNotification(
    id: '1',
    type: NotificationType.walkJoined,
    title: 'Lejla joined your walk',
    message: 'Riverside evening loop along the Miljacka · Tomorrow 18:30',
    timestamp: _now.subtract(const Duration(minutes: 3)),
  ),
  AppNotification(
    id: '2',
    type: NotificationType.dmMessage,
    title: 'New message from Amra Mehić-Hadžiomerović',
    message:
        'Are you coming on Sunday? We could meet at the tram stop and walk to '
        'Vrelo Bosne together, then grab coffee after.',
    timestamp: _now.subtract(const Duration(hours: 2)),
  ),
  AppNotification(
    id: '3',
    type: NotificationType.friendRequest,
    title: 'Emir sent you a friend request',
    message: 'Tap to see their profile',
    timestamp: _now.subtract(const Duration(days: 1)),
    isRead: true,
  ),
  AppNotification(
    id: '4',
    type: NotificationType.walkCancelled,
    title: 'Walk cancelled',
    message: 'Old town coffee walk was cancelled by the host',
    timestamp: _now.subtract(const Duration(days: 3)),
    isRead: true,
  ),
  AppNotification(
    id: '5',
    type: NotificationType.badgeEarned,
    title: 'New badge: 10 walks!',
    message: 'You finished your 10th walk. Keep it up!',
    timestamp: _now.subtract(const Duration(days: 9)),
    isRead: true,
  ),
];

Widget _screen(String state) {
  switch (state) {
    case 'notifications':
    case 'notifications_empty':
      SharedPreferences.setMockInitialValues({
        if (state == 'notifications')
          'app_notifications_test-user': [
            for (final n in _sampleNotifications()) jsonEncode(n.toJson()),
          ],
      });
      return const NotificationsScreen();
    case 'delete_account':
      return const DeleteAccountScreen(methodOverride: ReauthMethod.password);
    case 'delete_account_google':
      return const DeleteAccountScreen(methodOverride: ReauthMethod.google);
    case 'privacy':
      return const PrivacyPolicyScreen();
    case 'terms':
      return const TermsScreen();
    case 'safety':
      return const SafetyTipsScreen();
    case 'badges':
      return BadgesInfoScreen(
        badges: computeBadges(walksJoined: 6, eventsHosted: 1, totalKm: 12),
      );
    case 'leaderboard_rows':
      // Ranks past 3 used to crash (only three medals).
      return AppPage(
        title: 'Leaderboard',
        body: ListView(
          children: [
            for (var r = 1; r <= 6; r++)
              LeaderboardRow(
                rank: r,
                name: r == 2
                    ? 'Emir Begić Hadžiomerović-Kapetanović'
                    : 'Walker $r',
                subtitle: 'Last badge ${relativeDay(_now)}',
                value: '${20 - r}',
                valueLabel: 'badges',
              ),
          ],
        ),
      );
    case 'review_walk':
      return ReviewWalkScreen(
        walk: WalkEvent(
          id: 'w1',
          firestoreId: 'w1',
          hostUid: 'host1',
          title: 'Riverside evening loop along the Miljacka to Vrelo Bosne',
          dateTime: _now.subtract(const Duration(hours: 2)),
          distanceKm: 4.5,
          gender: 'Mixed',
          pace: 'Easy',
          meetingPlaceName: 'Wilsonovo šetalište, near the old tram stop',
        ),
        userId: 'me',
        userName: 'Osaid',
      );
    case 'login':
      return const LoginScreen();
    case 'signup':
      return const SignupScreen();
    case 'forgot_password':
      return const ForgotPasswordScreen();
    case 'friend_search':
      return const FriendSearchScreen();
    case 'edit_profile':
      return EditProfileScreen(
        profile: UserProfile(
          name: 'Osaid Abdullah Al-Rashidi Mehmedović',
          age: 34,
          gender: 'Male',
          bio:
              'Morning walker, coffee after. I host easy loops along the river '
              'most weekends — everyone is welcome, dogs too.',
        ),
      );
    default:
      SharedPreferences.setMockInitialValues({});
      return const ProviderScope(
        child: SettingsScreen(withAccountToggles: false),
      );
  }
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    NotificationStorage.currentUid = () => 'test-user';
  });

  fitGrid(
    screen: 'small',
    states: const [
      'settings',
      'notifications',
      'notifications_empty',
      'edit_profile',
      'friend_search',
      'login',
      'signup',
      'forgot_password',
      'review_walk',
      'privacy',
      'terms',
      'safety',
      'badges',
      'leaderboard_rows',
      'delete_account',
      'delete_account_google',
    ],
    build: _screen,
    scroll: () => find.byType(Scrollable).first,
  );

  testWidgets('unread notifications are counted in the header', (tester) async {
    await tester.pumpWidget(
      themedApp(_screen('notifications'), ThemeMode.light),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.text('Lejla joined your walk'), findsOneWidget);
  });

  testWidgets('delete stays disabled until the user confirms', (tester) async {
    await tester.pumpWidget(
      themedApp(_screen('delete_account'), ThemeMode.light),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Delete my account');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(find.text('I understand this is permanent'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });
}
