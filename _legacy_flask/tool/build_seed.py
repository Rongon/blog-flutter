"""从 web 端博客的 Markdown 生成 SQL Server 的种子数据。

原则：**移植，不创作**。除「行业观察」一篇外，文章全部来自
D:\\FrontEnd\\Program\\Program2026\\content\\posts\\，与 web 端逐篇对应；
封面也用 web 端同一批图片（assets/img/cover-*.webp）。

不参与移植的：
- dark-mode-is-not-inverting.md —— web 端没有发布（首页/文章列表里都没有），
  为了「完全一致」不放进来。

用法：
    python tool/build_seed.py
输出：
    api/seed.sql   （分类 + 文章，DELETE 后重建，可重复执行）
    api/schema.sql 收敛成「只建表 + 自查」
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
POSTS_DIR = Path(r"D:\FrontEnd\Program\Program2026\content\posts")
SCHEMA = ROOT / "api" / "schema.sql"
SEED = ROOT / "api" / "seed.sql"

# web 端没发布的草稿
SKIP = {"dark-mode-is-not-inverting.md"}

# 分类名 → 排序。分类直接取 Markdown 的 category 字段（技术 / 旅行），
# 不自己造「性能优化 / 工程化」这种二次分类——web 上不是这么分的。
CATEGORY_ORDER = {"技术": 1, "旅行": 2, "行业观察": 3}
CATEGORY_SLUG = {"技术": "tech", "旅行": "travel", "行业观察": "industry"}

# slug → 封面资源（与 web 端同一张图，压缩到 1000px 宽）
COVER_BY_SLUG = {
    "first-screen-30mb-to-1mb": "assets/img/cover-first-screen.webp",
    "preload-ab-test": "assets/img/cover-preload.webp",
    "one-deploy-two-sites": "assets/img/cover-one-deploy.webp",
    "lighthouse-50-reports": "assets/img/cover-lighthouse.webp",
    "types-saved-me-four-times": "assets/img/cover-types.webp",
    "vite-plugin-markdown": "assets/img/cover-vite-plugin.webp",
    "optimistic-comment-update": "assets/img/cover-optimistic.webp",
    "coastline": "assets/img/cover-coastline.webp",
}

INDUSTRY_POST = {
    "slug": "dental-lab-business",
    "title": "义齿加工厂的生意是怎么跑的：一张订单要过多少道手",
    "summary": "从诊所取模到成品寄回，一单义齿要经过下单、收模、设计、生产、质检、出货六道环节，每一道都会改变交期。",
    "category": "行业观察",
    "cover": "assets/covers/dental-lab-business.webp",
    "readingMinutes": 4,
    "publishedAt": "2026-12-05",
    "tags": ["义齿加工", "订单跟踪"],
    "paragraphs": [
        "义齿加工厂做的是 B2B 生意：客户不是病人，而是诊所和医院。诊所把病人的牙模或口内扫描数据寄过来，工厂做好牙冠、牙桥、活动义齿、正畸件，再寄回诊所。",
        "一张订单要过六道手：下单与确认、收模与登记、设计（CAD）、生产（切削、打印、铸造、上瓷）、质检、出货。任何一道卡住，交期就要改。",
        "所以这类工厂真正难管的不是“会不会做”，而是“同时在做的几百单，每单到哪一步了、会不会延期、出了返工怎么追溯”。这正是订单跟踪与生产管理系统存在的理由。",
    ],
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


def sql_escape(s: str) -> str:
    return s.replace("'", "''")


def nl_join(paragraphs: list[str]) -> str:
    return "\n\n".join(paragraphs)


def load_web_posts() -> list[dict]:
    posts = []
    for path in sorted(POSTS_DIR.glob("*.md")):
        if path.name in SKIP:
            continue
        meta, body = parse_front_matter(path.read_text(encoding="utf-8"))
        slug = path.stem
        category = meta.get("category") or "技术"
        date = meta.get("date", "2026-10-01")
        posts.append(
            {
                "slug": slug,
                "title": meta.get("title", slug),
                "summary": meta.get("summary", ""),
                "category": category,
                "cover": COVER_BY_SLUG.get(slug, "assets/covers/placeholder.webp"),
                "readingMinutes": int(meta.get("readingMinutes") or 5),
                "publishedAt": f"{date} 00:00:00",
                "tags": parse_tags(meta),
                "paragraphs": to_paragraphs(body),
            }
        )
    return posts


def build_seed(posts: list[dict]) -> str:
    categories = [(n, o) for n, o in CATEGORY_ORDER.items() if any(p["category"] == n for p in posts)]

    lines = [
        "-- 由 tool/build_seed.py 自动生成，不要手改。",
        "-- 内容移植自 web 端博客（8 篇）+ 1 篇行业观察。",
        "USE BlogDemo;",
        "GO",
        "",
        "DELETE FROM dbo.Comments;",
        "DELETE FROM dbo.Sessions;",
        "DELETE FROM dbo.Users;",
        "DELETE FROM dbo.PostTags;",
        "DELETE FROM dbo.Tags;",
        "DELETE FROM dbo.PostStats;",
        "DELETE FROM dbo.Posts;",
        "DELETE FROM dbo.Categories;",
        "GO",
        "",
        "INSERT INTO dbo.Categories (Name, Slug, SortNo) VALUES",
    ]
    rows = [f"    (N'{sql_escape(n)}', N'{CATEGORY_SLUG[n]}', {o})" for n, o in categories]
    lines.append(",\n".join(rows) + ";")
    lines.append("GO")
    lines.append("")

    all_tags: list[str] = []
    for p in posts:
        for tag in p.get("tags", []):
            if tag not in all_tags:
                all_tags.append(tag)

    if all_tags:
        lines.append("INSERT INTO dbo.Tags (Name) VALUES")
        lines.append(",\n".join(f"    (N'{sql_escape(t)}')" for t in all_tags) + ";")
        lines.append("GO")
        lines.append("")

    by_category: dict[str, list[dict]] = {}
    for p in posts:
        by_category.setdefault(p["category"], []).append(p)

    for name, _ in categories:
        lines.append(f"-- {name}")
        lines.append(
            "INSERT INTO dbo.Posts (CategoryId, Title, Summary, CoverUrl, ReadingMinutes, PublishedAt, Body) VALUES"
        )
        values = []
        for p in by_category[name]:
            values.append(
                "    ((SELECT Id FROM dbo.Categories WHERE Name = N'{cat}'),\n"
                "     N'{title}',\n"
                "     N'{summary}',\n"
                "     N'{cover}',\n"
                "     {rm},\n"
                "     '{pub}',\n"
                "     N'{body}')".format(
                    cat=sql_escape(name),
                    title=sql_escape(p["title"]),
                    summary=sql_escape(p["summary"]),
                    cover=sql_escape(p["cover"]),
                    rm=p["readingMinutes"],
                    pub=p["publishedAt"],
                    body=sql_escape(nl_join(p["paragraphs"])),
                )
            )
        lines.append(",\n".join(values) + ";")
        lines.append("GO")
        lines.append("")
        for p in by_category[name]:
            if not p.get("tags"):
                continue
            tag_values = ",\n".join(
                "    ((SELECT Id FROM dbo.Posts WHERE Title = N'{title}'),\n"
                "     (SELECT Id FROM dbo.Tags WHERE Name = N'{tag}'))".format(
                    title=sql_escape(p["title"]), tag=sql_escape(t))
                for t in p["tags"]
            )
            lines.append("INSERT INTO dbo.PostTags (PostId, TagId) VALUES")
            lines.append(tag_values + ";")
            lines.append("GO")
            lines.append("")

    # 点赞/浏览保留表结构（后端接口还在），但不再造随机假数据
    lines += [
        "-- 点赞/浏览量：界面不展示，值保持 0，不造假数据",
        "INSERT INTO dbo.PostStats (PostId, LikeCount, ViewCount)",
        "SELECT Id, 0, 0 FROM dbo.Posts;",
        "GO",
        "",
    ]
    return "\n".join(lines)


def split_schema_to_ddl(schema_text: str) -> str:
    if "INSERT INTO dbo.Categories" not in schema_text:
        return schema_text  # 已经收敛过一次了
    cut = schema_text.index("INSERT INTO dbo.Categories")
    ddl = schema_text[:cut].rstrip() + "\n"
    ddl = re.sub(r"(-- =+\n(-- .*\n)*-- =+\n?)+$", "", ddl).rstrip() + "\n"
    self_check = """
-- ============================================================
-- 自查：分类下的文章数、JOIN 能否跑通（种子数据由 seed.sql 负责）
-- ============================================================
SELECT c.Name AS 分类, COUNT(p.Id) AS 文章数
FROM dbo.Categories c
LEFT JOIN dbo.Posts p ON p.CategoryId = c.Id
GROUP BY c.Name, c.SortNo
ORDER BY c.SortNo;

SELECT TOP 3 p.Id, p.Title, c.Name AS 分类
FROM dbo.Posts p
JOIN dbo.Categories c ON c.Id = p.CategoryId
ORDER BY p.PublishedAt DESC;
GO
"""
    return ddl + self_check


def main() -> None:
    posts = load_web_posts()
    posts.append(
        {
            "slug": INDUSTRY_POST["slug"],
            "title": INDUSTRY_POST["title"],
            "summary": INDUSTRY_POST["summary"],
            "category": INDUSTRY_POST["category"],
            "cover": INDUSTRY_POST["cover"],
            "readingMinutes": INDUSTRY_POST["readingMinutes"],
            "tags": INDUSTRY_POST["tags"],
            "publishedAt": f"{INDUSTRY_POST['publishedAt']} 00:00:00",
            "paragraphs": INDUSTRY_POST["paragraphs"],
        }
    )
    posts.sort(key=lambda p: p["publishedAt"])

    SEED.write_text(build_seed(posts), encoding="utf-8", newline="\n")
    SCHEMA.write_text(
        split_schema_to_ddl(SCHEMA.read_text(encoding="utf-8")), encoding="utf-8", newline="\n"
    )

    print(f"文章 {len(posts)} 篇 -> {SEED}")
    for p in posts:
        print(f"  [{p['category']}] {p['title'][:30]}  {len(nl_join(p['paragraphs']))} 字")
    print(f"schema.sql 已收敛为纯 DDL -> {SCHEMA}")


if __name__ == "__main__":
    main()
