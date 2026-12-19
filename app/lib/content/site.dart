/// 站点文案与图片资源清单。
///
/// 这里的内容全部照搬 Web 端（https://rongon.github.io/Blog/）已发布的版本，
/// 不在这里改写文案——移植就是移植，取舍留给人。
library;

const String siteTitle = '技术博客';
const String siteSubtitle = 'FLUTTER · VUE 3 · EXPRESS · POSTGRESQL';

const String heroTitle = '我做大前端，也在做 AI 相关的东西。';
const String heroSubtitle = '这个站点本身就是一个可测量的实验品——同一份内容，优化前和优化后各部署一版，数字都摆在明面上。';
const String heroImage = 'assets/img/hero-coast.webp';
const String heroCaption = '题图 · 海岸线，下午四点';

/// 首页「风景图片」九宫格。
const List<String> galleryImages = <String>[
  'assets/img/gallery-coast-02.webp',
  'assets/img/gallery-coast-03.webp',
  'assets/img/gallery-coast-04.webp',
  'assets/img/gallery-coast-05.webp',
  'assets/img/gallery-coast-06.webp',
  'assets/img/gallery-coast-07.webp',
  'assets/img/gallery-coast-08.webp',
  'assets/img/gallery-coast-09.webp',
  'assets/img/gallery-coast-11.webp',
];

class ProjectEntry {
  const ProjectEntry({
    required this.title,
    required this.meta,
    required this.description,
    required this.highlights,
    required this.stack,
  });

  final String title;
  final String meta;
  final String description;
  final List<String> highlights;
  final List<String> stack;
}

const ProjectEntry blogProject = ProjectEntry(
  title: 'Blog · 技术博客与性能实验',
  meta: '独立开发 · 2026.10 – 至今',
  description: '本站。同一份内容，优化前后各部署一版，数字公开展示对比。',
  highlights: <String>[
    '构建时把 Markdown 编译成 HTML，浏览器不做渲染转换',
    '站内提供优化前 / 优化后两个入口，同一份源码构建两次，数字可对照',
  ],
  stack: <String>[
    'Vue 3',
    'TypeScript',
    'Vite',
    'Pinia',
    'Markdown-it',
    'Shiki',
  ],
);

class AboutSection {
  const AboutSection({
    required this.title,
    required this.paragraphs,
    this.bullets = const <String>[],
  });

  final String title;
  final List<String> paragraphs;
  final List<String> bullets;
}

const List<AboutSection> aboutSections = <AboutSection>[
  AboutSection(
    title: '我在做什么',
    paragraphs: <String>[
      '这几年主要做中后台系统：表单、表格、详情、权限这些东西。重复的部分抽成可复用的配置和组件，让新页面尽量靠拼装完成。',
      '业余时间在做这个站点，一半是为了写东西，一半是为了把「怎么验证一件事真的变快了」当成一个正经问题来对待。',
    ],
  ),
  AboutSection(
    title: '我平时用什么',
    paragraphs: <String>[],
    bullets: <String>[
      '语言：JavaScript / TypeScript / HTML / CSS / SCSS',
      '框架：Vue 3 / React / uni-app',
      '工程化：Vite / Webpack / pnpm / ESLint / Prettier / Git',
      '常用库：Vue Router / Pinia / Element Plus / Axios',
    ],
  ),
  AboutSection(
    title: '经历',
    paragraphs: <String>[],
    bullets: <String>[
      '2023 – 至今　前端开发 · 中后台系统',
      '2019 – 2023　江苏科技大学 · 物联网工程 · 本科',
    ],
  ),
  AboutSection(
    title: '这个站是怎么做的',
    paragraphs: <String>[],
    bullets: <String>[
      '文章是 Markdown，放在仓库里，构建的时候编译成 HTML，浏览器不做这一步',
      '登录走 GitHub OAuth，评论存在自己的 PostgreSQL 里，Flutter 与 Web 共用一套 /api 接口',
      '性能优化是逐项实测的，站内保留了两个版本，随时可以对照',
    ],
  ),
];
