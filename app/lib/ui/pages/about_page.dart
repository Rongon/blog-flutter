import 'package:material_ui/material_ui.dart';

import '../../content/site.dart';
import '../theme.dart';
import '../widgets/section_header.dart';

/// 关于页：四段文案照搬 Web 端。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: <Widget>[
        Text('关于', style: text.displaySmall?.copyWith(fontSize: 30)),
        const SizedBox(height: 6),
        Text('大前端 · 中后台系统 · 性能实验', style: text.labelSmall),
        for (final section in aboutSections) ...<Widget>[
          SectionHeader(title: section.title),
          for (final paragraph in section.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(paragraph, style: text.bodyMedium),
            ),
          for (final bullet in section.bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 9, right: 8),
                    child: Container(width: 4, height: 4, color: c.muted),
                  ),
                  Expanded(
                    child: Text(
                      bullet,
                      style: text.bodyMedium?.copyWith(height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 12),
        Rule(),
        const SizedBox(height: 12),
        Text('联系方式与简历不上线，需要时我可以直接发。', style: text.labelSmall),
      ],
    );
  }
}
