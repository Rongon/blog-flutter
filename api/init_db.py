"""把 schema.sql 灌进 SQL Server。

pyodbc 不认 SSMS 的 GO 批处理分隔符，所以这里按行切批、逐批执行。
连接参数与 app.py 完全一致（读 db.py 的环境变量），只是库名固定为 master。

用法：
    .venv\\Scripts\\python.exe init_db.py
"""

from __future__ import annotations

import re
import sys

import pyodbc

import db

SCHEMA_FILE = "schema.sql"
SEED_FILE = "seed.sql"
GO_PATTERN = re.compile(r"^\s*GO\s*$", re.IGNORECASE)


def split_batches(sql_text: str) -> list[str]:
    batches: list[str] = []
    current: list[str] = []
    for line in sql_text.splitlines():
        if GO_PATTERN.match(line):
            batch = "\n".join(current).strip()
            if batch:
                batches.append(batch)
            current = []
        else:
            current.append(line)
    tail = "\n".join(current).strip()
    if tail:
        batches.append(tail)
    return batches


def master_connection_string() -> str:
    # 复用 db.py 的身份设置，只把库名换成 master（建库必须在 master 上下文执行）
    auth = (
        f"UID={db.USER};PWD={db.PASSWORD};" if db.USER else "Trusted_Connection=yes;"
    )
    return (
        f"DRIVER={{{db.DRIVER}}};SERVER={db.SERVER};DATABASE=master;"
        f"{auth}Encrypt=no;TrustServerCertificate=yes;"
    )


def main() -> int:
    batches: list[str] = []
    for name in (SCHEMA_FILE, SEED_FILE):
        with open(name, encoding="utf-8") as f:
            file_batches = split_batches(f.read())
        print(f"{name}: {len(file_batches)} 个批次")
        batches.extend(file_batches)

    print(f"共 {len(batches)} 个批次，连接 {db.SERVER} ...")
    conn = pyodbc.connect(master_connection_string(), autocommit=True, timeout=10)
    cursor = conn.cursor()

    for index, batch in enumerate(batches, start=1):
        head = batch.splitlines()[0][:60]
        try:
            cursor.execute(batch)
            while cursor.nextset():
                pass
            print(f"  [{index:02d}/{len(batches)}] OK   {head}")
        except pyodbc.Error as err:
            print(f"  [{index:02d}/{len(batches)}] FAIL {head}")
            print(f"        {err.args[0]}")
            conn.close()
            return 1

    cursor.execute(
        """
        SELECT c.Name, COUNT(p.Id)
        FROM BlogDemo.dbo.Categories c
        LEFT JOIN BlogDemo.dbo.Posts p ON p.categoryId = c.Id
        GROUP BY c.Name, c.SortNo
        ORDER BY c.SortNo
        """
    )
    print("\n各分类文章数：")
    for name, count in cursor.fetchall():
        print(f"  {name}: {count}")

    cursor.execute("SELECT COUNT(*) FROM BlogDemo.dbo.Posts")
    print("文章总数：", cursor.fetchone()[0])

    conn.close()
    print("\n初始化完成")
    return 0


if __name__ == "__main__":
    sys.exit(main())
