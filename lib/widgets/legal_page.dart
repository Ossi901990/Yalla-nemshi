// lib/widgets/legal_page.dart
//
// Shared layout for Privacy Policy and Terms (2026 style): header, "last
// updated" label, then numbered sections with bullet lists.
import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'ui/ui_kit.dart';

class LegalSection {
  const LegalSection(this.title, {this.text, this.bullets = const []});
  final String title;
  final String? text;
  final List<String> bullets;
}

class LegalPage extends StatelessWidget {
  const LegalPage({
    super.key,
    required this.title,
    required this.intro,
    required this.sections,
    this.updated,
    this.numbered = true,
    this.outro,
  });

  final String title;

  /// "Last updated" date; null hides the label.
  final String? updated;
  final String intro;
  final List<LegalSection> sections;
  final bool numbered;

  /// Closing line under the sections.
  final String? outro;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppPage(
      title: title,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.page,
          AppSpace.xxl,
        ),
        children: [
          if (updated != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: PillLabel(text: 'UPDATED ${updated!.toUpperCase()}'),
            ),
            const SizedBox(height: AppSpace.lg),
          ],
          Text(intro, style: AppText.body(16, color: p.text)),
          const SizedBox(height: AppSpace.lg),
          for (var i = 0; i < sections.length; i++) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    numbered
                        ? '${i + 1}. ${sections[i].title}'
                        : sections[i].title,
                    textScaler: AppText.headlineScaler(context),
                    style: AppText.display(20, color: p.text),
                  ),
                  if (sections[i].text != null) ...[
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      sections[i].text!,
                      style: AppText.body(15, color: p.textMuted),
                    ),
                  ],
                  for (final b in sections[i].bullets)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(top: 8, right: 10),
                            decoration: const BoxDecoration(
                              color: AppPalette.coral,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              b,
                              style: AppText.body(15, color: p.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
          ],
          if (outro != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              outro!,
              textAlign: TextAlign.center,
              style: AppText.body(15, color: p.text, weight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}
