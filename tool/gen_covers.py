"""给 9 篇文章生成报纸风格的封面图（1200x800，webp）。

为什么不用现成图片：内容是技术博客，随手找的素材要么版权不清、要么和报纸调性打架。
这里用代码画"栏目封面"——纸色底、细黑框、大号宋体栏目名 + 期号，和 App 的版面一致，
而且不依赖任何外部素材（可重复生成、可追溯）。

刻意不把文章标题画进封面：详情页正文上方已经有标题，封面再写一遍就是重复。
封面只表达"栏目 + 期号"，标题交给文本渲染。

用法：
    python tool/gen_covers.py
输出：
    app/assets/covers/<slug>.webp   （slug 与数据库 CoverUrl 字段一致）
"""

from __future__ import annotations

import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

W, H = 1200, 800
PAPER = (246, 242, 233)
INK = (26, 26, 26)
MUTED = (110, 104, 94)
RULE = (60, 58, 54)

# 分类 → 强调色（与 App 里分类标签同色系）
CATEGORY_COLORS = {
    "性能优化": (40, 82, 110),
    "工程化": (122, 74, 40),
    "类型系统": (94, 62, 96),
    "设计": (60, 96, 74),
    "行业观察": (140, 60, 50),
}

FONT_DIR = Path(os.environ.get("WINDIR", r"C:\Windows")) / "Fonts"


def load_font(name: str, size: int) -> ImageFont.FreeTypeFont:
    for candidate in (name, "msyh.ttc", "simsun.ttc", "simhei.ttf"):
        path = FONT_DIR / candidate
        if path.exists():
            try:
                return ImageFont.truetype(str(path), size)
            except OSError:
                continue
    return ImageFont.load_default()


def draw_wrapped(draw: ImageDraw.ImageDraw, text: str, font, x: int, y: int,
                 max_width: int, line_gap: int) -> int:
    """按字符宽度折行（中文逐字断行即可），返回结束的 y。"""
    line = ""
    for ch in text:
        if draw.textlength(line + ch, font=font) > max_width:
            draw.text((x, y), line, font=font, fill=INK)
            y += font.size + line_gap
            line = ch
        else:
            line += ch
    if line:
        draw.text((x, y), line, font=font, fill=INK)
        y += font.size + line_gap
    return y


def make_cover(post: dict, out_path: Path) -> None:
    img = Image.new("RGB", (W, H), PAPER)
    draw = ImageDraw.Draw(img)

    # 纸张上的细微横纹，避免纯色显得像占位图
    for yy in range(0, H, 4):
        shade = -3 if (yy // 4) % 2 else 0
        draw.line([(0, yy), (W, yy)], fill=tuple(c + shade for c in PAPER))

    category_name = post["category"]["name"]
    accent = CATEGORY_COLORS.get(category_name, (90, 90, 90))

    # 外框 + 顶部细线
    draw.rectangle([40, 40, W - 40, H - 40], outline=RULE, width=2)
    draw.line([(40, 128), (W - 40, 128)], fill=RULE, width=2)

    # 左上：站点名；右上：日期
    draw.text((72, 74), "技术博客", font=load_font("simhei.ttf", 28), fill=INK)
    draw.text((W - 320, 76), post["publishedAt"][:10], font=load_font("simhei.ttf", 22), fill=MUTED)

    # 右侧大号期号（浅灰，压在栏目名后面）
    serial = f"{post['id']:02d}"
    draw.text((W - 300, 190), serial, font=load_font("simsun.ttc", 300), fill=(228, 222, 208))

    # 主体：栏目名，大号宋体
    draw.text((78, 250), category_name, font=load_font("simsun.ttc", 104), fill=accent)

    # 栏目名下面一条短横线
    draw.line([(80, 400), (80 + 160, 400)], fill=accent, width=4)

    # 报脚：色块 + 阅读时长
    draw.rectangle([72, H - 120, 72 + 12, H - 76], fill=accent)
    draw.text(
        (104, H - 116),
        f"{post['readingMinutes']} MIN READ · {post['category']['slug']}",
        font=load_font("msyh.ttc", 24),
        fill=INK,
    )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path, "WEBP", quality=86, method=6)


def main() -> None:
    import json

    root = Path(__file__).resolve().parent.parent
    data = json.loads((root / "app/assets/posts.json").read_text(encoding="utf-8"))
    out_dir = root / "app/assets/covers"

    for post in data["posts"]:
        # 数据库里存的是 assets/covers/xxx.webp，这里取文件名
        name = Path(post["coverUrl"]).stem + ".webp"
        make_cover(post, out_dir / name)
        print(f"  {name}")

    print(f"\n共生成 {len(data['posts'])} 张 -> {out_dir}")


if __name__ == "__main__":
    main()
