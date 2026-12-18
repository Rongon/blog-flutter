#!/usr/bin/env node
/**
 * 从 Flask 接口导出文章数据，生成 App 的离线兜底文件 app/assets/posts.json
 *
 * 为什么要有这一步：
 *   面试现场可能没有网络、也可能忘了起后端。App 在请求失败时会回落到这份 JSON，
 *   所以它是"演示底线"，而不是可选项。
 *
 * 用法：
 *   node tool/export_posts.mjs                 # 默认 http://127.0.0.1:5000
 *   node tool/export_posts.mjs http://x:5000   # 指定后端地址
 */

import { writeFile, mkdir } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const outFile = resolve(here, '../app/assets/posts.json');
const base = (process.argv[2] || 'http://127.0.0.1:5000').replace(/\/$/, '');

async function getJson(path) {
  const res = await fetch(`${base}${path}`);
  if (!res.ok) {
    throw new Error(`${path} -> HTTP ${res.status}`);
  }
  return res.json();
}

async function main() {
  const list = await getJson('/api/posts?page=1&pageSize=50');
  const details = [];
  const tags = await getJson('/api/tags');

  for (const item of list.items) {
    const full = await getJson(`/api/posts/${item.id}`);
    details.push({
      id: full.id,
      title: full.title,
      summary: full.summary,
      coverUrl: full.coverUrl,
      readingMinutes: full.readingMinutes,
      publishedAt: full.publishedAt,
      category: full.category,
      tags: full.tags ?? [],
      likeCount: full.likeCount,
      viewCount: full.viewCount,
      body: full.body,
    });
  }

  const payload = {
    generatedAt: new Date().toISOString(),
    source: `${base}/api/posts`,
    tags: tags.items,
    posts: details,
  };

  await mkdir(dirname(outFile), { recursive: true });
  await writeFile(outFile, `${JSON.stringify(payload, null, 2)}\n`, 'utf8');

  const bytes = Buffer.byteLength(JSON.stringify(payload));
  console.log(`已导出 ${details.length} 篇 -> app/assets/posts.json (${(bytes / 1024).toFixed(1)} KB)`);
}

main().catch((err) => {
  console.error(`导出失败：${err.message}`);
  console.error('确认后端已启动：flutter/api/start.cmd');
  process.exit(1);
});
