// lib/screens/terms_screen.dart
//
// Terms of Service. Have it reviewed before publishing, and add a contact
// email (see docs/HANDOFF.md).
import 'package:flutter/material.dart';

import '../widgets/legal_page.dart';

class TermsScreen extends StatelessWidget {
  static const String routeName = '/terms';

  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'Terms of Service',
      updated: '28 Nov 2026',
      intro:
          'These terms apply when you use Yalla Nemshi. Please read them '
          'before joining or hosting walks.',
      sections: [
        LegalSection(
          'Agreement',
          text:
              'By using Yalla Nemshi you agree to these terms. If you do not '
              'agree, please do not use the app.',
        ),
        LegalSection(
          'Using the app',
          text:
              'You may use Yalla Nemshi for personal, non-commercial purposes. '
              'Do not copy or redistribute the app or its content without '
              'our permission.',
        ),
        LegalSection(
          'Your account',
          bullets: [
            'Keep your login details private.',
            'You are responsible for what happens under your account.',
            'Tell us straight away if you think someone else is using it.',
            'Follow the laws that apply where you walk.',
          ],
        ),
        LegalSection(
          'Being a good walker',
          text: 'Do not use the app to:',
          bullets: [
            'Harass, threaten or intimidate other people.',
            'Post false, hateful or misleading information.',
            'Do anything illegal.',
            'Disrupt the app or try to access data that is not yours.',
          ],
        ),
        LegalSection(
          'Safety',
          text:
              'Walks are organised by users, not by us, and you join them at '
              'your own risk. We are not responsible for injuries, lost or '
              'stolen belongings, disputes between users, or weather and '
              'other hazards. Use common sense, meet in public places and '
              'follow local safety rules.',
        ),
        LegalSection(
          'No guarantees',
          text:
              'The app is provided "as is". We do not promise that it will '
              'always be available, accurate or free of errors.',
        ),
        LegalSection(
          'Limitation of liability',
          text:
              'As far as the law allows, Yalla Nemshi is not liable for '
              'indirect, incidental or consequential damages that come from '
              'using, or not being able to use, the app.',
        ),
        LegalSection(
          'Suspending accounts',
          text:
              'We may suspend or close accounts that break these terms, for '
              'example after reports from other users.',
        ),
        LegalSection(
          'Changes',
          text:
              'We may update these terms. Continuing to use the app after a '
              'change means you accept the new terms.',
        ),
        LegalSection(
          'Contact',
          text: 'Questions about these terms? Contact the Yalla Nemshi team.',
        ),
      ],
    );
  }
}
