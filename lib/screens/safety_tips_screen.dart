// lib/screens/safety_tips_screen.dart
import 'package:flutter/material.dart';

import '../widgets/legal_page.dart';

class SafetyTipsScreen extends StatelessWidget {
  const SafetyTipsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'Safety tips',
      numbered: false,
      intro:
          'Yalla Nemshi is about feeling safe, welcome and comfortable while '
          'walking with others. Please read these tips before joining or '
          'hosting a walk.',
      outro:
          'Thank you for helping make Yalla Nemshi a safe and friendly space '
          'for everyone 💚',
      sections: [
        LegalSection(
          'Before the walk',
          bullets: [
            'Choose meeting points in public, well-lit places (parks, main '
                'entrances, busy streets).',
            'Tell a friend or family member where you are going if you are '
                'meeting people for the first time.',
            'Wear comfortable shoes and bring water, especially for longer '
                'walks.',
            'Check the weather and dress for it.',
          ],
        ),
        LegalSection(
          'During the walk',
          bullets: [
            "Respect everyone's pace and personal space. Ask the group before "
                'changing the route.',
            'Stay on pavements and safe paths whenever you can.',
            "Don't share sensitive personal information with people you just "
                'met.',
            'If you ever feel unsafe or uncomfortable, you can leave the walk '
                'at any time.',
          ],
        ),
        LegalSection(
          'Hosting a walk',
          bullets: [
            'Be clear in the description: pace, distance and who the walk is '
                'for.',
            'Arrive a little early to welcome walkers at the meeting point.',
            "Post any change (time, place) in the walk's group chat as early "
                'as possible.',
            'If someone seems uncomfortable or falls behind, check in kindly.',
          ],
        ),
        LegalSection(
          'Community guidelines',
          bullets: [
            'Be kind and respectful in what you say and do.',
            'Discrimination, harassment and hateful behaviour are not welcome.',
            "Only create real walks you plan to attend. Don't post fake or "
                'misleading information.',
            'If something feels wrong, report the walk from its page, or block '
                'or report the person from your friends list. Blocked people '
                'cannot message you or send you friend requests.',
          ],
        ),
      ],
    );
  }
}
