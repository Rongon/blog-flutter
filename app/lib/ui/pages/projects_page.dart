import 'package:material_ui/material_ui.dart';

import '../../content/site.dart';
import '../theme.dart';
import '../widgets/section_header.dart';
import 'project_detail_page.dart';

/// 项目页：列表 + 详情，与 Web 端「全部项目 → 项目详情」一致。
/// 目前只有一个项目，但列表页先立好，将来多了直接往里加。
class ProjectsPage extends StatelessWidget {
  const ProjectsPage({super.key});

  static const List<ProjectEntry> _projects = <ProjectEntry>[blogProject];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: <Widget>[
        Text('项目', style: text.displaySmall?.copyWith(fontSize: 30)),
        const SizedBox(height: 6),
        Text('做过的、以及正在做的', style: text.labelSmall),
        const SizedBox(height: 8),
        for (final project in _projects)
          InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ProjectDetailPage(project: project),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(title: project.title),
                Text(
                  project.meta,
                  style: text.labelSmall?.copyWith(color: c.accent),
                ),
                const SizedBox(height: 10),
                Text(project.description, style: text.bodyMedium),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final tech in project.stack)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: c.paperAlt,
                          border: Border.all(color: c.rule),
                        ),
                        child: Text(tech, style: text.labelSmall),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '看细节 →',
                  style: text.labelSmall?.copyWith(color: c.accent),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
