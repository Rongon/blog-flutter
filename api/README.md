# 后端：Flask + SQL Server

这是 App 的数据源。三个接口、三张表，故意不引 ORM——岗位要求写的是"能写基础 SQL"，
ORM 会把这段能力藏起来，面试时反而没东西可讲。

## 一分钟跑起来

```bat
:: 1. 初始化数据库（幂等，会先删库）
init_db.cmd

:: 2. 启动服务（窗口别关）
start.cmd
```

打开 <http://127.0.0.1:5000/api/health>，返回 `"status": "ok"` 即成功。

## 依赖

| 组件 | 版本 | 说明 |
| --- | --- | --- |
| Python | 3.11 | 项目内 `.venv` |
| Flask | 3.1.3 | 开发服务器，绑定 `127.0.0.1` |
| pyodbc | 5.5.0 | 走 ODBC，不用 ORM |
| SQL Server | 2022 Express | 实例 `.\SQLEXPRESS` |
| ODBC Driver | 17 for SQL Server | 机器已装，不需要装 18 |

重装依赖：

```bat
.venv\Scripts\python.exe -m pip install -r requirements.txt -i https://pypi.tuna.tsinghua.edu.cn/simple
```

## 连接配置

`db.py` 读取环境变量，留空则走 Windows 身份验证：

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `SQL_SERVER` | `127.0.0.1,1433` | 也可写 `.\SQLEXPRESS` |
| `SQL_DATABASE` | `BlogDemo` | |
| `SQL_DRIVER` | `ODBC Driver 17 for SQL Server` | |
| `SQL_USER` | 空 | 空 = `Trusted_Connection=yes` |
| `SQL_PASSWORD` | 空 | 配合 `SQL_USER` |

**默认不落密码文件**。需要 SQL 身份验证时：

```bat
set SQL_USER=sa
set SQL_PASSWORD=你的密码
start.cmd
```

`.env` 也在支持范围内（环境变量优先），但 `.env` 已被 `.gitignore` 排除，
提交到仓库的只有 `.env.example`。

## 接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/health` | 数据库版本 + 库名，用于确认连通 |
| GET | `/api/posts?category=&page=&pageSize=` | 列表，JOIN 三表 + `OFFSET/FETCH` 分页 |
| GET | `/api/posts/<id>` | 详情，含正文 |
| POST | `/api/posts/<id>/like` | 点赞 +1，返回最新计数 |

完整字段见 [`../docs/接口契约.md`](../docs/接口契约.md)。

## 几处刻意的取舍（面试会问）

1. **不用 ORM**：SQL 手写，分页用 `OFFSET ? ROWS FETCH NEXT ? ROWS ONLY`，
   `pageSize` 有上下限校验（1–50），防止一次拉全表。
2. **全部参数化**：`category` 用正则白名单挡掉 `' OR 1=1--` 这类输入，
   其余走 `?` 占位符。注入尝试返回 400 而不是 500。
3. **点赞用单条 UPDATE**：`SET LikeCount = LikeCount + 1`，
   不做"先查后写"，避免并发下的丢更新（也就是常说的 read-modify-write 竞态）。
4. **`Encrypt=no;TrustServerCertificate=yes`**：本地实例用自签证书，
   开加密要额外配证书链。这是**开发环境**的取舍，生产必须开加密。
5. **CORS 放开为 `*`**：只为了 Flutter Web 调试方便。真实项目应改成白名单，
   并且在网关层做，不在应用里。
6. **异常不外泄**：`pyodbc.Error` 统一转 503，返回体只有 code/message，
   堆栈留在日志里。客户端不该看到数据库结构。

## 目录

```text
api/
├── app.py            # 三个接口 + 统一错误处理 + CORS
├── db.py             # 连接串、查询封装（参数化、短连接）
├── init_db.py        # 按 GO 切批执行 schema.sql
├── schema.sql        # 建库建表 + 9 篇种子数据
├── requirements.txt
├── .env.example
├── init_db.cmd       # 双击：初始化数据库
└── start.cmd         # 双击：启动服务
```
