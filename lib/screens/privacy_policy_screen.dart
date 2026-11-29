// lib/screens/privacy_policy_screen.dart
//
// Describes what the app really collects and who can see it (rewritten
// 2026-11-28 to match the app). Have it reviewed before publishing, and add
// a contact email (see docs/HANDOFF.md).
import 'package:flutter/material.dart';

import '../widgets/legal_page.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  static const String routeName = '/privacy-policy';

  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'Privacy Policy',
      updated: '29 Nov 2026',
      intro:
          'Yalla Nemshi ("we") helps people find walks and walk together. '
          'This page explains what information the app collects, why, and who '
          'can see it.',
      sections: [
        LegalSection(
          'What we collect',
          bullets: [
            'Account: your name and email address. Passwords are handled by '
                'Firebase Authentication; we never see them.',
            'Profile: photo, age, gender and bio, only if you add them.',
            'Walks: walks you create or join, check-ins, and the reviews and '
                'ratings you leave.',
            'Messages: walk group chats and direct messages with friends.',
            'Location: while you use the app, to show walks near you and to '
                'pick meeting points. During a walk you started or checked in '
                'to, the app records your route to show distance and your walk '
                'summary.',
            'Crash reports: if the app crashes, a report with your device '
                'model, system version and app version helps us fix it.',
          ],
        ),
        LegalSection(
          'How we use it',
          text:
              'Only to run the app: showing walks, connecting walkers, chats, '
              'notifications, your stats and badges, and fixing problems. We '
              "don't sell your information and the app has no ads.",
        ),
        LegalSection(
          'Who can see what',
          bullets: [
            'Other users can see your name, photo and bio, the open walks you '
                'host or join, and your reviews.',
            'Private walks are visible only to the host, people who joined, '
                'and people with the invite code.',
            'Your email address is never shown to other users.',
            'Chats are visible only to the people in that walk or that '
                'conversation.',
            'You can block anyone. Blocked people cannot message you or send '
                'you friend requests.',
          ],
        ),
        LegalSection(
          'Services we use',
          bullets: [
            'Google Firebase stores your account and app data, sends '
                'notifications and collects crash reports.',
            'Google Sign-In, if you choose to log in with Google.',
            'OpenStreetMap shows the maps and finds places you search for. '
                'The map area and your search text are sent to its servers.',
          ],
        ),
        LegalSection(
          'Your choices',
          bullets: [
            'Change or remove your profile details at any time in Edit '
                'profile.',
            'Turn notifications on or off in Settings.',
            "Deny location access in your phone's settings. Nearby walks, "
                'maps and route recording will not work without it.',
            'Hide yourself from public leaderboards in Settings.',
            'Download a copy of your walk history in Settings → Download my '
                'data.',
            'Delete your account at any time in Settings → Delete account. '
                'This removes your profile, messages, reviews, friends and '
                'routes, and cancels upcoming walks you host.',
          ],
        ),
        LegalSection(
          'Security',
          text:
              'Access to your data is protected by security rules on our '
              'servers. No method of storing or sending data is 100% secure, '
              'so we cannot guarantee absolute security.',
        ),
        LegalSection(
          'Changes to this policy',
          text:
              'We may update this policy. When we do, we will change the date '
              'at the top of this page.',
        ),
        LegalSection(
          'Contact',
          text: 'Questions about your data? Contact the Yalla Nemshi team.',
        ),
      ],
    );
  }
}
