import 'package:material_ui/material_ui.dart';

/// 报纸风配色：纸色底、墨色字、一条细线做分隔，不要渐变和阴影。
/// 浅色/深色两套，通过 ThemeExtension 取用——不写死在任何 widget 里。
@immutable
class BlogColors extends ThemeExtension<BlogColors> {
  const BlogColors({
    required this.paper,
    required this.paperAlt,
    required this.ink,
    required this.muted,
    required this.rule,
    required this.accent,
  });

  final Color paper;
  final Color paperAlt;
  final Color ink;
  final Color muted;
  final Color rule;
  final Color accent;

  static const light = BlogColors(
    paper: Color(0xFFF6F2E9),
    paperAlt: Color(0xFFEDE8DC),
    ink: Color(0xFF1A1A1A),
    muted: Color(0xFF6B665C),
    rule: Color(0xFFD5CEBE),
    accent: Color(0xFF1F3A5F),
  );

  static const dark = BlogColors(
    paper: Color(0xFF15161A),
    paperAlt: Color(0xFF1F2027),
    ink: Color(0xFFE9E5DA),
    muted: Color(0xFF9A948A),
    rule: Color(0xFF34353D),
    accent: Color(0xFF9DB9DA),
  );

  @override
  BlogColors copyWith({
    Color? paper,
    Color? paperAlt,
    Color? ink,
    Color? muted,
    Color? rule,
    Color? accent,
  }) {
    return BlogColors(
      paper: paper ?? this.paper,
      paperAlt: paperAlt ?? this.paperAlt,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      rule: rule ?? this.rule,
      accent: accent ?? this.accent,
    );
  }

  @override
  BlogColors lerp(BlogColors? other, double t) {
    if (other == null) {
      return this;
    }
    return BlogColors(
      paper: Color.lerp(paper, other.paper, t)!,
      paperAlt: Color.lerp(paperAlt, other.paperAlt, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      rule: Color.lerp(rule, other.rule, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}

/// 取当前主题的报纸配色。所有 widget 统一走这个，别直接读常量。
BlogColors blogColors(BuildContext context) =>
    Theme.of(context).extension<BlogColors>() ?? BlogColors.light;

ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? BlogColors.dark : BlogColors.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: brightness,
      ).copyWith(
        surface: c.paper,
        onSurface: c.ink,
        primary: c.accent,
        outlineVariant: c.rule,
      );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    // Web 端 CanvasKit 没有内置中文字形，离线环境下也拿不到 Google Fonts 的
    // Noto 回退，必须自带一份 CJK 字体，否则中文全是方框。
    // 同时把 fontFamily 直接设成它：只挂 fallback 时，芯片这类组件用的是
    // Roboto 的度量去算宽度、却用 STSong 去画字形，文字会被截成一个字。
    fontFamily: 'STSong',
    fontFamilyFallback: const ['STSong'],
    extensions: <ThemeExtension<dynamic>>[c],
  );

  return base.copyWith(
    scaffoldBackgroundColor: c.paper,
    canvasColor: c.paper,
    dividerColor: c.rule,
    textTheme: base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        color: c.ink,
        fontWeight: FontWeight.w700,
        height: 1.15,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        color: c.ink,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        color: c.ink,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        color: c.ink,
        fontWeight: FontWeight.w700,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        color: c.ink,
        height: 1.7,
      ),
      bodySmall: base.textTheme.bodySmall?.copyWith(color: c.muted),
      labelSmall: base.textTheme.labelSmall?.copyWith(
        color: c.muted,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.ink,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.paper,
      indicatorColor: c.paperAlt,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w600),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? c.accent : c.muted,
          size: 22,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: c.paperAlt,
      selectedColor: c.ink,
      side: BorderSide(color: c.rule),
      labelStyle: TextStyle(color: c.ink, fontSize: 12),
      secondaryLabelStyle: TextStyle(color: c.paper, fontSize: 12),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.paperAlt,
      isDense: true,
      hintStyle: TextStyle(color: c.muted, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: c.rule),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: c.rule),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: c.accent, width: 1.4),
      ),
    ),
  );
}

/// 一条 1px 分隔线——报纸的分栏靠线，不靠阴影。
class Rule extends StatelessWidget {
  const Rule({super.key, this.thickness = 1});

  final double thickness;

  @override
  Widget build(BuildContext context) {
    return Container(height: thickness, color: blogColors(context).rule);
  }
}
