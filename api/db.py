"""数据库访问层：pyodbc + 裸 SQL，不引 ORM（对应 JD 第 4 条"能写基础 SQL"）。

设计取舍：
- 连接串全部来自环境变量，密码不落代码（对应 JD 第 5 条"安全隐患意识"）。
- 所有 SQL 使用参数化占位符 `?`，不做字符串拼接（防注入）。
- 每次请求开一条短连接：demo 规模下最简单，也避免连接泄漏。
"""

from __future__ import annotations

import os
from contextlib import contextmanager
from pathlib import Path

import pyodbc

_ENV_FILE = Path(__file__).with_name(".env")


def _load_env_file() -> None:
    """极简 .env 读取：只为免掉 python-dotenv 这个依赖。已存在的环境变量优先。"""
    if not _ENV_FILE.exists():
        return
    for raw in _ENV_FILE.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip())


_load_env_file()

DRIVER = os.getenv("SQL_DRIVER", "ODBC Driver 17 for SQL Server")
SERVER = os.getenv("SQL_SERVER", "127.0.0.1,1433")
DATABASE = os.getenv("SQL_DATABASE", "BlogDemo")
# 留空 = 使用 Windows 身份验证（凭据来自当前 Windows 登录，不落任何文件）
USER = os.getenv("SQL_USER", "")
PASSWORD = os.getenv("SQL_PASSWORD", "")


def connection_string() -> str:
    if USER:
        auth = f"UID={USER};PWD={PASSWORD};"
    else:
        auth = "Trusted_Connection=yes;"
    return (
        f"DRIVER={{{DRIVER}}};"
        f"SERVER={SERVER};"
        f"DATABASE={DATABASE};"
        f"{auth}"
        # 本地 demo 关闭传输加密：实例用的是自签证书，开加密要额外配证书链。
        # 真实环境必须改成 Encrypt=yes 并把服务端证书装进受信任根存储。
        "Encrypt=no;TrustServerCertificate=yes;"
    )


@contextmanager
def get_connection():
    conn = pyodbc.connect(connection_string(), timeout=5)
    try:
        yield conn
    finally:
        conn.close()


def _to_dicts(cursor) -> list[dict]:
    columns = [col[0] for col in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


def query_all(sql: str, params: tuple = ()) -> list[dict]:
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        return _to_dicts(cursor)


def query_one(sql: str, params: tuple = ()) -> dict | None:
    rows = query_all(sql, params)
    return rows[0] if rows else None


def insert(sql: str, params: tuple = ()) -> int:
    """执行一条 INSERT，返回自增主键。

    用 SCOPE_IDENTITY() 而不是 @@IDENTITY：只取当前作用域，触发器写的号不会串进来。
    前面加 SET NOCOUNT ON，否则 INSERT 的行数结果会排在 SELECT 前面，
    pyodbc 报 "Previous SQL was not a query"。
    """
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(
            "SET NOCOUNT ON; " + sql + "; SELECT CAST(SCOPE_IDENTITY() AS INT) AS new_id;", params
        )
        while cursor.description is None:
            if not cursor.nextset():
                raise RuntimeError("INSERT 没有返回自增主键")
        new_id = cursor.fetchone()[0]
        conn.commit()
        return int(new_id)


def execute(sql: str, params: tuple = ()) -> int:
    """执行写操作，返回受影响行数。"""
    with get_connection() as conn:
        cursor = conn.cursor()
        cursor.execute(sql, params)
        affected = cursor.rowcount
        conn.commit()
        return affected
