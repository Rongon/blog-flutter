import 'package:material_ui/material_ui.dart';

import '../../content/site.dart';
import '../theme.dart';

/// 项目详情：对应 Web 端的 /projects/:slug。
/// 「看本站在线地址」在演示里指向本地后端，不写死线上域名。
class ProjectDetailPage extends StatelessWidget {
  const ProjectDetailPage({super.key, required this.project});

  final ProjectEntry project;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('项目', style: text.labelSmall),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Rule(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
        children: <Widget>[
          Text(project.meta, style: text.labelSmall?.copyWith(color: c.accent)),
          const SizedBox(height: 8),
          Text(project.title, style: text.displaySmall),
          const SizedBox(height: 14),
          Text(project.description, style: text.bodyMedium),
          const SizedBox(height: 20),
          Text('做了什么', style: text.titleMedium?.copyWith(fontSize: 14)),
          const SizedBox(height: 10),
          for (final item in project.highlights)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Container(width: 4, height: 4, color: c.ink),
                  ),
                  Expanded(
                    child: Text(
                      item,
                      style: text.bodySmall?.copyWith(height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          Text('技术栈', style: text.titleMedium?.copyWith(fontSize: 14)),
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
          const SizedBox(height: 24),
          Rule(),
          const SizedBox(height: 12),
          Text(
            '同一份内容的两个端：Web（Vue 3）与 Flutter。文章随 App 打包，离线也能读；'
            '登录与评论走同一套 Express + PostgreSQL 接口。',
            style: text.bodySmall?.copyWith(color: c.muted, height: 1.7),
          ),
        ],
      ),
    );
  }
}
