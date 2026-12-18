-- ============================================================
-- 现代牙科面试 demo · 数据库初始化脚本
-- 目标实例：.\SQLEXPRESS（SQL Server 2022 Express）
-- 执行方式：init_db.py（按 GO 切批）或 SSMS 里全选执行（F5）
-- 幂等：可重复执行，先删库再建库
-- ============================================================

USE master;
GO

IF DB_ID('BlogDemo') IS NOT NULL
BEGIN
    ALTER DATABASE BlogDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BlogDemo;
END
GO

CREATE DATABASE BlogDemo;
GO

USE BlogDemo;
GO

-- ------------------------------------------------------------
-- 分类表：给列表页做筛选，同时用于演示 JOIN
-- ------------------------------------------------------------
CREATE TABLE dbo.Categories
(
    Id       INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Name     NVARCHAR(32)  NOT NULL,
    Slug     VARCHAR(32)   NOT NULL,
    SortNo   INT           NOT NULL DEFAULT 0
);
GO

CREATE UNIQUE INDEX UX_Categories_Slug ON dbo.Categories(Slug);
GO

-- ------------------------------------------------------------
-- 文章表
-- ------------------------------------------------------------
CREATE TABLE dbo.Posts
(
    Id              INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CategoryId      INT            NOT NULL,
    Title           NVARCHAR(120)  NOT NULL,
    Summary         NVARCHAR(300)  NOT NULL,
    CoverUrl        NVARCHAR(300)  NULL,
    ReadingMinutes  INT            NOT NULL DEFAULT 3,
    PublishedAt     DATETIME2(0)   NOT NULL,
    Body            NVARCHAR(MAX)  NOT NULL,
    CONSTRAINT FK_Posts_Categories FOREIGN KEY (CategoryId) REFERENCES dbo.Categories(Id)
);
GO

CREATE INDEX IX_Posts_Category_PublishedAt ON dbo.Posts(CategoryId, PublishedAt DESC);
GO

-- ------------------------------------------------------------
-- 统计表：与文章一对一，JOIN 的第三张表
-- ------------------------------------------------------------
CREATE TABLE dbo.PostStats
(
    PostId     INT NOT NULL PRIMARY KEY,
    LikeCount  INT NOT NULL DEFAULT 0,
    ViewCount  INT NOT NULL DEFAULT 0,
    CONSTRAINT FK_PostStats_Posts FOREIGN KEY (PostId) REFERENCES dbo.Posts(Id) ON DELETE CASCADE
);
GO

-- ------------------------------------------------------------
-- 标签：一篇文章多标签，多对多（文章页的标签筛选要用）
-- ------------------------------------------------------------
CREATE TABLE dbo.Tags
(
    Id   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Name NVARCHAR(32) NOT NULL
);
GO

CREATE UNIQUE INDEX UX_Tags_Name ON dbo.Tags(Name);
GO

CREATE TABLE dbo.PostTags
(
    PostId INT NOT NULL,
    TagId  INT NOT NULL,
    CONSTRAINT PK_PostTags PRIMARY KEY (PostId, TagId),
    CONSTRAINT FK_PostTags_Posts FOREIGN KEY (PostId) REFERENCES dbo.Posts(Id) ON DELETE CASCADE,
    CONSTRAINT FK_PostTags_Tags  FOREIGN KEY (TagId)  REFERENCES dbo.Tags(Id)  ON DELETE CASCADE
);
GO

CREATE INDEX IX_PostTags_TagId ON dbo.PostTags(TagId);
GO

-- ------------------------------------------------------------
-- 用户：自己实现的账号（不依赖第三方鉴权，现场断网也能演）
-- 只存 PBKDF2 摘要，不存明文密码
-- ------------------------------------------------------------
CREATE TABLE dbo.Users
(
    Id           INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Nickname     NVARCHAR(32)  NOT NULL,
    PasswordHash NVARCHAR(200) NOT NULL,
    CreatedAt    DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME()
);
GO

CREATE UNIQUE INDEX UX_Users_Nickname ON dbo.Users(Nickname);
GO

-- ------------------------------------------------------------
-- 会话：Bearer token → 用户，带过期时间（对应 web 端的登录态）
-- ------------------------------------------------------------
CREATE TABLE dbo.Sessions
(
    Token     CHAR(64)    NOT NULL PRIMARY KEY,
    UserId    INT         NOT NULL,
    ExpiresAt DATETIME2(0) NOT NULL,
    CONSTRAINT FK_Sessions_Users FOREIGN KEY (UserId) REFERENCES dbo.Users(Id) ON DELETE CASCADE
);
GO

CREATE INDEX IX_Sessions_UserId ON dbo.Sessions(UserId);
GO

-- ------------------------------------------------------------
-- 留言：文章详情页的评论区
-- ------------------------------------------------------------
CREATE TABLE dbo.Comments
(
    Id        INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    PostId    INT            NOT NULL,
    UserId    INT            NOT NULL,
    Content   NVARCHAR(300)  NOT NULL,
    CreatedAt DATETIME2(0)   NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT FK_Comments_Posts FOREIGN KEY (PostId) REFERENCES dbo.Posts(Id) ON DELETE CASCADE,
    CONSTRAINT FK_Comments_Users FOREIGN KEY (UserId) REFERENCES dbo.Users(Id)
);
GO

CREATE INDEX IX_Comments_Post_CreatedAt ON dbo.Comments(PostId, CreatedAt DESC);
GO

-- ============================================================
-- 自查：分类下的文章数、JOIN 能否跑通（种子数据由 seed.sql 负责）
-- ============================================================
SELECT c.Name AS 分类, COUNT(p.Id) AS 文章数
FROM dbo.Categories c
LEFT JOIN dbo.Posts p ON p.CategoryId = c.Id
GROUP BY c.Name, c.SortNo
ORDER BY c.SortNo;

SELECT TOP 3 p.Id, p.Title, c.Name AS 分类, s.LikeCount, s.ViewCount
FROM dbo.Posts p
JOIN dbo.Categories c ON c.Id = p.CategoryId
JOIN dbo.PostStats s ON s.PostId = p.Id
ORDER BY p.PublishedAt DESC;
GO
