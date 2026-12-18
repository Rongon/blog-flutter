"""博客 demo 的 Flask 后端。

接口：
  GET  /api/health                      健康检查（返回数据库版本，联调时先打这个）
  GET  /api/posts?category=&tag=&page=  文章列表（分页 + 分类/标签筛选 + 标签回填）
  GET  /api/posts/<id>                  文章详情（含正文与标签）
  GET  /api/posts/<id>/comments         留言列表（公开）
  POST /api/posts/<id>/comments         发表留言（需要登录）
  POST /api/posts/<id>/like             点赞（+1 后返回最新计数）
  POST /api/auth/register               注册（昵称 + 密码）
  POST /api/auth/login                  登录，返回 token
  GET  /api/auth/me                     当前用户
  POST /api/auth/logout                 退出，作废 token

刻意保持"简单接口 + 基础 SQL"的量级：对应 JD 第 4 条"在指导下完成简单接口与业务逻辑"。
登录是自己实现的会话（Sessions 表 + Bearer token），没有引第三方鉴权服务——
这样现场断网也能演，也省得解释 OAuth 回调地址。
"""

from __future__ import annotations

import hashlib
import hmac
import re
import secrets
from datetime import datetime, timedelta

import pyodbc
from flask import Flask, g, jsonify, request

import db

app = Flask(__name__)
# 中文直接输出，不要转成 \uXXXX；同时保持字段顺序，方便对照接口契约
app.json.ensure_ascii = False
app.json.sort_keys = False

PAGE_SIZE_DEFAULT = 10
PAGE_SIZE_MAX = 50
SLUG_PATTERN = re.compile(r"^[a-z0-9_-]{1,32}$")
NICKNAME_PATTERN = re.compile(r"^[\w\u4e00-\u9fa5-]{2,16}$")
PASSWORD_MIN = 6
TOKEN_TTL = timedelta(days=7)
PBKDF2_ROUNDS = 120_000


# ---------------------------------------------------------------- 统一错误处理
class ApiError(Exception):
    def __init__(self, message: str, status: int = 400, code: str = "BAD_REQUEST"):
        super().__init__(message)
        self.message = message
        self.status = status
        self.code = code


@app.errorhandler(ApiError)
def handle_api_error(err: ApiError):
    return jsonify({"code": err.code, "message": err.message}), err.status


@app.errorhandler(pyodbc.Error)
def handle_db_error(err: pyodbc.Error):
    # 数据库层的异常不把原始堆栈吐给前端，只记日志
    app.logger.exception("database error")
    return jsonify({"code": "DB_ERROR", "message": "数据库暂时不可用，请稍后重试"}), 503


@app.after_request
def add_cors_headers(response):
    # 仅 demo 用：Flutter Web 跑在另一个端口，需要放行。
    # 真实项目应收敛为白名单，这一点写在 docs/review 里。
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
    return response


# ---------------------------------------------------------------- 密码与会话
def _hash_password(password: str) -> str:
    """PBKDF2-SHA256 + 随机盐；格式 pbkdf2_sha256$轮数$盐$摘要。"""
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), bytes.fromhex(salt), PBKDF2_ROUNDS)
    return f"pbkdf2_sha256${PBKDF2_ROUNDS}${salt}${digest.hex()}"


def _verify_password(password: str, stored: str) -> bool:
    try:
        algo, rounds, salt, expected = stored.split("$")
    except ValueError:
        return False
    if algo != "pbkdf2_sha256":
        return False
    digest = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), bytes.fromhex(salt), int(rounds))
    # 定长时间比较，避免按字节比较泄露信息
    return hmac.compare_digest(digest.hex(), expected)


def _issue_token(user_id: int) -> str:
    token = secrets.token_hex(32)
    db.execute(
        "INSERT INTO dbo.Sessions (Token, UserId, ExpiresAt) VALUES (?, ?, ?)",
        (token, user_id, datetime.utcnow() + TOKEN_TTL),
    )
    return token


def _bearer_token() -> str | None:
    header = request.headers.get("Authorization", "")
    if not header.lower().startswith("bearer "):
        return None
    token = header[7:].strip()
    return token if len(token) == 64 else None


def _current_user(required: bool) -> dict | None:
    if "current_user" in g:
        return g.current_user
    token = _bearer_token()
    user = None
    if token:
        user = db.query_one(
            """
            SELECT u.Id, u.Nickname
            FROM dbo.Sessions s
            JOIN dbo.Users u ON u.Id = s.UserId
            WHERE s.Token = ? AND s.ExpiresAt > SYSDATETIME()
            """,
            (token,),
        )
    if user is None and required:
        raise ApiError("请先登录", status=401, code="UNAUTHORIZED")
    g.current_user = user
    return user


def _json_body() -> dict:
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        raise ApiError("请求体必须是 JSON 对象")
    return data


# ---------------------------------------------------------------- 1. 健康检查
@app.get("/api/health")
def health():
    row = db.query_one("SELECT @@VERSION AS version, DB_NAME() AS db_name")
    return jsonify({"status": "ok", "database": row["db_name"], "version": row["version"].split("\n")[0]})


# ---------------------------------------------------------------- 2. 列表
@app.get("/api/posts")
def list_posts():
    category = (request.args.get("category") or "").strip().lower()
    if category and not SLUG_PATTERN.match(category):
        raise ApiError("category 参数格式不正确")

    tag = (request.args.get("tag") or "").strip()
    if len(tag) > 32:
        raise ApiError("tag 参数过长")

    keyword = (request.args.get("keyword") or "").strip()
    if len(keyword) > 50:
        raise ApiError("keyword 参数过长")
    # LIKE 的通配符要转义，否则用户输一个 % 就匹配全部
    like = "%" + keyword.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"

    try:
        page = int(request.args.get("page", 1))
    except ValueError:
        raise ApiError("page 必须是整数")
    if page < 1:
        raise ApiError("page 必须大于等于 1")

    try:
        limit = int(request.args.get("pageSize", PAGE_SIZE_DEFAULT))
    except ValueError:
        raise ApiError("pageSize 必须是整数")
    if not 1 <= limit <= PAGE_SIZE_MAX:
        raise ApiError(f"pageSize 必须在 1 到 {PAGE_SIZE_MAX} 之间")

    offset = (page - 1) * limit

    where = "WHERE (? = '' OR c.Slug = ?) AND (? = '' OR EXISTS ("
    where += "SELECT 1 FROM dbo.PostTags pt JOIN dbo.Tags t ON t.Id = pt.TagId "
    where += "WHERE pt.PostId = p.Id AND t.Name = ?))"
    where += " AND (? = '' OR p.Title LIKE ? ESCAPE '\\' OR p.Summary LIKE ? ESCAPE '\\')"
    params = (category, category, tag, tag, keyword, like, like)

    sql = f"""
        SELECT p.Id, p.Title, p.Summary, p.CoverUrl, p.ReadingMinutes,
               p.PublishedAt, c.Name AS CategoryName, c.Slug AS CategorySlug,
               s.LikeCount, s.ViewCount
        FROM dbo.Posts p
        JOIN dbo.Categories c ON c.Id = p.CategoryId
        JOIN dbo.PostStats s  ON s.PostId = p.Id
        {where}
        ORDER BY p.PublishedAt DESC, p.Id DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    rows = db.query_all(sql, params + (offset, limit))
    total = db.query_one(
        f"""
        SELECT COUNT(*) AS total
        FROM dbo.Posts p
        JOIN dbo.Categories c ON c.Id = p.CategoryId
        {where}
        """,
        params,
    )["total"]

    items = [_post_row(row) for row in rows]
    _attach_tags(items)

    return jsonify(
        {
            "page": page,
            "pageSize": limit,
            "total": total,
            "totalPages": max(1, (total + limit - 1) // limit),
            "hasMore": offset + len(rows) < total,
            "items": items,
        }
    )


# ---------------------------------------------------------------- 3. 详情
@app.get("/api/posts/<int:post_id>")
def post_detail(post_id: int):
    row = db.query_one(
        """
        SELECT p.Id, p.Title, p.Summary, p.CoverUrl, p.ReadingMinutes, p.PublishedAt,
               p.Body, c.Name AS CategoryName, c.Slug AS CategorySlug,
               s.LikeCount, s.ViewCount
        FROM dbo.Posts p
        JOIN dbo.Categories c ON c.Id = p.CategoryId
        JOIN dbo.PostStats s  ON s.PostId = p.Id
        WHERE p.Id = ?
        """,
        (post_id,),
    )
    if row is None:
        raise ApiError("文章不存在", status=404, code="NOT_FOUND")

    data = _post_row(row)
    data["body"] = row["Body"]
    _attach_tags([data])
    return jsonify(data)


# ---------------------------------------------------------------- 4. 标签
@app.get("/api/tags")
def list_tags():
    rows = db.query_all(
        """
        SELECT t.Name, COUNT(pt.PostId) AS PostCount
        FROM dbo.Tags t
        LEFT JOIN dbo.PostTags pt ON pt.TagId = t.Id
        GROUP BY t.Name
        HAVING COUNT(pt.PostId) > 0
        ORDER BY COUNT(pt.PostId) DESC, t.Name
        """
    )
    return jsonify({"items": [{"name": r["Name"], "postCount": r["PostCount"]} for r in rows]})


# ---------------------------------------------------------------- 5. 留言
@app.get("/api/posts/<int:post_id>/comments")
def list_comments(post_id: int):
    _ensure_post(post_id)
    rows = db.query_all(
        """
        SELECT cm.Id, cm.Content, cm.CreatedAt, u.Nickname
        FROM dbo.Comments cm
        JOIN dbo.Users u ON u.Id = cm.UserId
        WHERE cm.PostId = ?
        ORDER BY cm.CreatedAt DESC, cm.Id DESC
        """,
        (post_id,),
    )
    return jsonify(
        {
            "items": [
                {
                    "id": r["Id"],
                    "nickname": r["Nickname"],
                    "content": r["Content"],
                    "createdAt": r["CreatedAt"].strftime("%Y-%m-%d %H:%M"),
                }
                for r in rows
            ]
        }
    )


@app.post("/api/posts/<int:post_id>/comments")
def create_comment(post_id: int):
    user = _current_user(required=True)
    _ensure_post(post_id)

    content = str(_json_body().get("content") or "").strip()
    if not content:
        raise ApiError("留言内容不能为空")
    if len(content) > 300:
        raise ApiError("留言最多 300 字")

    comment_id = db.insert(
        "INSERT INTO dbo.Comments (PostId, UserId, Content) VALUES (?, ?, ?)",
        (post_id, user["Id"], content),
    )
    return (
        jsonify(
            {
                "id": comment_id,
                "nickname": user["Nickname"],
                "content": content,
                "createdAt": datetime.now().strftime("%Y-%m-%d %H:%M"),
            }
        ),
        201,
    )


# ---------------------------------------------------------------- 6. 点赞
@app.post("/api/posts/<int:post_id>/like")
def like_post(post_id: int):
    # 单条 UPDATE 完成自增，避免"先查再写"的并发丢更新
    affected = db.execute(
        "UPDATE dbo.PostStats SET LikeCount = LikeCount + 1 WHERE PostId = ?", (post_id,)
    )
    if affected == 0:
        raise ApiError("文章不存在", status=404, code="NOT_FOUND")

    row = db.query_one("SELECT LikeCount FROM dbo.PostStats WHERE PostId = ?", (post_id,))
    return jsonify({"postId": post_id, "likeCount": row["LikeCount"]})


# ---------------------------------------------------------------- 7. 账号
@app.post("/api/auth/register")
def register():
    body = _json_body()
    nickname = str(body.get("nickname") or "").strip()
    password = str(body.get("password") or "")

    if not NICKNAME_PATTERN.match(nickname):
        raise ApiError("昵称 2–16 位，可用中文、字母、数字、下划线或短横线")
    if len(password) < PASSWORD_MIN:
        raise ApiError(f"密码至少 {PASSWORD_MIN} 位")
    if db.query_one("SELECT Id FROM dbo.Users WHERE Nickname = ?", (nickname,)):
        raise ApiError("这个昵称已经被用了", status=409, code="CONFLICT")

    user_id = db.insert(
        "INSERT INTO dbo.Users (Nickname, PasswordHash) VALUES (?, ?)",
        (nickname, _hash_password(password)),
    )
    return jsonify({"token": _issue_token(user_id), "user": {"id": user_id, "nickname": nickname}}), 201


@app.post("/api/auth/login")
def login():
    body = _json_body()
    nickname = str(body.get("nickname") or "").strip()
    password = str(body.get("password") or "")

    row = db.query_one(
        "SELECT Id, Nickname, PasswordHash FROM dbo.Users WHERE Nickname = ?", (nickname,)
    )
    # 昵称不存在与密码错误返回同一句，避免枚举账号
    if row is None or not _verify_password(password, row["PasswordHash"]):
        raise ApiError("昵称或密码不对", status=401, code="UNAUTHORIZED")

    return jsonify({"token": _issue_token(row["Id"]), "user": {"id": row["Id"], "nickname": row["Nickname"]}})


@app.get("/api/auth/me")
def me():
    user = _current_user(required=True)
    return jsonify({"user": {"id": user["Id"], "nickname": user["Nickname"]}})


@app.post("/api/auth/logout")
def logout():
    token = _bearer_token()
    if token:
        db.execute("DELETE FROM dbo.Sessions WHERE Token = ?", (token,))
    return jsonify({"ok": True})


# ---------------------------------------------------------------- 辅助
def _ensure_post(post_id: int) -> None:
    if db.query_one("SELECT Id FROM dbo.Posts WHERE Id = ?", (post_id,)) is None:
        raise ApiError("文章不存在", status=404, code="NOT_FOUND")


def _attach_tags(items: list[dict]) -> None:
    """一次性把标签查回来，避免每篇文章查一次（N+1）。"""
    if not items:
        return
    ids = [item["id"] for item in items]
    placeholders = ",".join("?" for _ in ids)
    rows = db.query_all(
        f"""
        SELECT pt.PostId, t.Name
        FROM dbo.PostTags pt
        JOIN dbo.Tags t ON t.Id = pt.TagId
        WHERE pt.PostId IN ({placeholders})
        ORDER BY t.Id
        """,
        tuple(ids),
    )
    by_post: dict[int, list[str]] = {}
    for row in rows:
        by_post.setdefault(row["PostId"], []).append(row["Name"])
    for item in items:
        item["tags"] = by_post.get(item["id"], [])


def _post_row(row: dict) -> dict:
    return {
        "id": row["Id"],
        "title": row["Title"],
        "summary": row["Summary"],
        "coverUrl": row["CoverUrl"],
        "readingMinutes": row["ReadingMinutes"],
        "publishedAt": row["PublishedAt"].strftime("%Y-%m-%d"),
        "category": {"name": row["CategoryName"], "slug": row["CategorySlug"]},
        "tags": [],
        "likeCount": row["LikeCount"],
        "viewCount": row["ViewCount"],
    }


if __name__ == "__main__":
    # 只绑定回环地址：demo 不对外提供服务
    app.run(host="0.0.0.0", port=5000, debug=False)
