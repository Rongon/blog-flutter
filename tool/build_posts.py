"""从 web 端博客的 Markdown 生成 Flutter 端打包用的文章数据。

原则：**移植，不创作**。文章全部来自
D:\\FrontEnd\\Program\\Program2026\\content\\posts\\，与 web 端逐篇对应（含 slug）；
封面用已经打进 App 的同一批资源（assets/img/cover-*.webp / assets/covers/*.webp）。

用法：
    python tool/build_posts.py
输出：
    app/assets/posts.json
"""

from __future__ import annotations

import json
import re
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent  # flutter/
WEB_REPO = ROOT.parent / "Program2026"
POSTS_DIR = WEB_REPO / "content" / "posts"
TARGET = ROOT / "app" / "assets" / "posts.json"

# 分类名 → slug。分类直接取 Markdown 的 category 字段（技术 / 旅行），
# 不自己造「性能优化 / 工程化」这种二次分类——web 上不是这么分的。
CATEGORY_SLUG = {"技术": "tech", "旅行": "travel", "行业观察": "industry"}
DEFAULT_CATEGORY = "技术"
DEFAULT_DATE = "2026-10-01"

# slug → 封面资源（与 web 端同一张图）
COVER_BY_SLUG = {
    "first-screen-30mb-to-1mb": "assets/img/cover-first-screen.webp",
    "preload-ab-test": "assets/img/cover-preload.webp",
    "one-deploy-two-sites": "assets/img/cover-one-deploy.webp",
    "lighthouse-50-reports": "assets/img/cover-lighthouse.webp",
    "types-saved-me-four-times": "assets/img/cover-types.webp",
    "vite-plugin-markdown": "assets/img/cover-vite-plugin.webp",
    "optimistic-comment-update": "assets/img/cover-optimistic.webp",
    "coastline": "assets/img/cover-coastline.webp",
    "dark-mode-is-not-inverting": "assets/covers/dark-mode-is-not-inverting.webp",
}


def parse_front_matter(text: str) -> tuple[dict, str]:
    if not text.startswith("---"):
        return {}, text
    end = text.find("\n---", 3)
    if end == -1:
        return {}, text
    raw = text[3:end].strip("\n")
    body = text[end + 4 :].lstrip("\n")
    meta: dict[str, str] = {}
    for line in raw.splitlines():
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        meta[key.strip()] = value.strip()
    return meta, body


def parse_tags(meta: dict) -> list[str]:
    """frontmatter 里写作 tags: [性能优化, Lighthouse]，方括号和引号都要去掉。"""
    raw = (meta.get("tags") or "").strip()
    if raw.startswith("[") and raw.endswith("]"):
        raw = raw[1:-1]
    tags = [t.strip().strip("'\"") for t in raw.split(",")]
    return [t for t in tags if t]


def strip_inline(s: str) -> str:
    s = re.sub(r"!\[[^\]]*\]\([^)]*\)", "", s)
    s = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", s)
    s = s.replace("**", "").replace("__", "")
    s = s.replace("`", "")
    return s.strip()


def to_paragraphs(body: str) -> list[str]:
    """Markdown → 纯文本段落：丢表格和代码块，保留标题文本与列表项。"""
    out: list[str] = []
    in_fence = False
    buf: list[str] = []
    for line in body.splitlines():
        stripped = line.strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        if stripped.startswith("|"):
            continue
        if not stripped:
            if buf:
                out.append(" ".join(buf))
                buf = []
            continue
        if stripped.startswith("#"):
            stripped = stripped.lstrip("#").strip()
        buf.append(stripped)
    if buf:
        out.append(" ".join(buf))
    cleaned = [strip_inline(p) for p in out]
    return [p for p in cleaned if len(p) > 8]


def load_web_posts() -> list[dict]:
    posts = []
    for path in sorted(POSTS_DIR.glob("*.md")):
        meta, body = parse_front_matter(path.read_text(encoding="utf-8"))
        slug = path.stem
        category_name = meta.get("category") or DEFAULT_CATEGORY
        day = meta.get("date") or DEFAULT_DATE
        posts.append(
            {
                "slug": slug,
                "title": meta.get("title", slug),
                "summary": meta.get("summary", ""),
                "category": {
                    "name": category_name,
                    "slug": CATEGORY_SLUG.get(category_name, "other"),
                },
                "coverUrl": COVER_BY_SLUG.get(slug, "assets/covers/placeholder.webp"),
                "readingMinutes": int(meta.get("readingMinutes") or 5),
                "publishedAt": f"{day}T00:00:00",
                "tags": parse_tags(meta),
                "body": "\n\n".join(to_paragraphs(body)),
            }
        )
    # 最新在前：首页「最近写的」直接吃前 8 条。
    posts.sort(key=lambda p: (p["publishedAt"], p["slug"]), reverse=True)
    return posts


def main() -> None:
    posts = load_web_posts()
    payload = {
        "generatedAt": date.today().isoformat(),
        "source": "Program2026/content/posts",
        "posts": posts,
    }
    TARGET.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"文章 {len(posts)} 篇 -> {TARGET}")
    for p in posts:
        print(f"  [{p['category']['name']}] {p['slug']}  {len(p['body'])} 字")


if __name__ == "__main__":
    main()
