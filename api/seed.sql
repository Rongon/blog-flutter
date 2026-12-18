-- 由 tool/build_seed.py 自动生成，不要手改。
-- 内容移植自 web 端博客（8 篇）+ 1 篇行业观察。
USE BlogDemo;
GO

DELETE FROM dbo.Comments;
DELETE FROM dbo.Sessions;
DELETE FROM dbo.Users;
DELETE FROM dbo.PostTags;
DELETE FROM dbo.Tags;
DELETE FROM dbo.PostStats;
DELETE FROM dbo.Posts;
DELETE FROM dbo.Categories;
GO

INSERT INTO dbo.Categories (Name, Slug, SortNo) VALUES
    (N'技术', N'tech', 1),
    (N'旅行', N'travel', 2),
    (N'行业观察', N'industry', 3);
GO

INSERT INTO dbo.Tags (Name) VALUES
    (N'摄影'),
    (N'工程实践'),
    (N'Vue'),
    (N'Supabase'),
    (N'Vite'),
    (N'Markdown'),
    (N'TypeScript'),
    (N'性能优化'),
    (N'Lighthouse'),
    (N'部署'),
    (N'GitHub Actions'),
    (N'预加载'),
    (N'图片优化'),
    (N'义齿加工'),
    (N'订单跟踪');
GO

-- 技术
INSERT INTO dbo.Posts (CategoryId, Title, Summary, CoverUrl, ReadingMinutes, PublishedAt, Body) VALUES
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'评论先上屏，再管它有没有发出去',
     N'乐观更新本身十分钟就能写完，剩下的两百行都在处理失败、重复和翻页。这篇文章说的是那些收尾工作。',
     N'assets/img/cover-optimistic.webp',
     9,
     '2026-01-27 00:00:00',
     N'博客的评论区用的是「乐观更新」：点发表之后，评论立刻出现在列表里，请求在后台跑。

这个决定的理由很朴素 —— 网络只要慢半拍，用户就会觉得「我点了，它没反应」，然后再点一次。于是同一条评论发了两遍，而这本来是界面该解决的问题，不该让用户自己小心。

乐观更新把顺序反过来：先认为它会成功。

写到这里十分钟就够了。剩下的时间全花在收尾上。

这一块最容易讲错的地方，是代码里有两个长得像、作用完全不同的 id：

- 临时 id 不上服务端。它的唯一用途是：成功时知道该替换哪一行，失败时知道该删哪一行。 - clientId 会写进数据库。同一次「发表」如果重试，它保持不变，数据库靠 (author_id, client_id) 的唯一约束把重复的那次挡掉。

一开始我把这两个东西当成一个，用临时 id 去当幂等键 —— 结果刷新页面之后就失效了，因为临时 id 只活在内存里。

失败时删掉最后一条是错的。因为在等待期间用户可能又发了一条，pop() 删掉的未必是刚才那条。

最后一行是重点，也是最容易漏的一行。失败了只是把评论删掉，用户打的字就白打了 —— 他会觉得这个功能在惩罚他。

幂等的坑：不是所有重复都是「唯一约束冲突」

这部分是我在这篇文章里唯一想强调的技术细节。

按直觉，重复提交会触发唯一约束，错误码 23505。所以只要把 23505 当成成功就行了。这里有个顺序问题，光看代码看不出来：

数据库上的频率限制触发器是 BEFORE INSERT，它比唯一约束先执行。

于是「同一条评论重试」拿到的很可能不是 23505，而是我们自己在触发器里 raise 的 RATE_LIMITED。用户看到的是一句「发得太快了」，但那条评论其实已经写进库了。他会以为失败，然后换一句话再发一遍 —— 评论区多了一条他以为没发出去的留言。

修法是：出错时不管什么错，都先查一下这个 client_id 在库里是不是已经存在。

代价是失败路径多一次查询。失败本来就是少数，这个代价可以接受；而「用户以为没发出去、其实发出去了」这种状态一旦出现，是没法自动纠正的。

1. 界面：请求进行中按钮禁用 + loading。正常操作点不出第二次。 2. 数据：同一个 client_id 只能创建一条。

第二层才是关键。第一层会被绕过 —— 用户刷新页面、开两个标签页、或者干脆用脚本刷。界面的约束是体验，数据的约束才是正确性。

翻页会把本地新评论冲掉

「加载更多」带来一个新问题：第 2 页的数据回来之后，如果直接替换整个列表，会把还没同步到服务端的本地新评论冲掉。

做法是把本地新增和远端分页分开维护，合并时按 id 去重。翻页只影响远端那一份，本地那份不动。这一块的代码比乐观更新本身还长。

不测就等于没做。三个办法：

- DevTools 的 Network 面板切成 Offline，点发表。 - 用本地 mock 让接口返回 500。 - 断网状态下点发表，再恢复网络。

第三条看着像在测幂等，其实测不出来 —— 因为用户主动重发时是新的 clientId。

这里要说清楚幂等键到底防什么：它防的是「同一个请求被发出去两次」——浏览器或代理层重试、双击绕过了按钮禁用、两个标签页提交了同一份内容。它不防「用户看到失败之后主动再发一次」：在用户眼里那是第二条评论，系统里也应该是第二条。

把这两件事混起来，就会写出一个「重试复用旧 id」的实现，然后出现另一种 bug：用户改了错别字重发，结果什么都没发生 —— 因为被当成重复挡掉了。

乐观更新适合「写入之后不需要立刻拿到权威结果」的场景：评论、点赞、收藏、草稿。

反过来，涉及金额、库存、名额这类东西必须悲观 —— 先等服务端确认再显示。因为在这种场景里，「先显示成功再回滚」的代价不是一次体验不好，而是用户按错误的信息做了下一步决定。

判断标准一句话：出错了能不能干净地退回去，且这个错误不会让用户做出错误的下一个动作。'),
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'让 Markdown 在构建的时候变成 HTML，别让浏览器去做',
     N'一个 220 行的 Vite 插件，把 .md 编译成 JS 模块。收益不只是省流量，还有「Markdown 里写的东西改不了线上行为」。',
     N'assets/img/cover-vite-plugin.webp',
     8,
     '2026-02-10 00:00:00',
     N'这个站的每篇文章都写在 content/posts/*.md 里。构建的时候，它们会被编译成普通的 JS 模块，产物里只有 HTML 字符串。

换句话说：访客的浏览器从头到尾没有见过 Markdown，也没有下载过任何 Markdown 解析器。

先说清楚这不是唯一做法。常见的三选一：

我选了第二个。理由不是「最快」，是它符合博客的实际情况：文章一两个月才改一次，而首屏每次都要重新加载。

一个 Vite 插件最少需要什么

非常少。核心就是一个 transform：

三个细节值得单独说：

一、返回的必须是 JS 源码，不是 HTML。 Vite 的插件管线和 Rollup 一样，transform 的返回值会被当成一个模块继续参与后续处理。所以要把 HTML 转义后塞进 export const html = "..."。用 JSON.stringify 而不是手拼引号，是因为文章里有反引号、换行、中文标点，手拼必然出错。

二、enforce: ''pre'' 不是可选项。 Vite 核心插件默认会处理 .md —— 它不认识这个扩展名，于是当成 JS 去解析，直接报语法错。enforce: ''pre'' 让这个插件排在核心插件之前，.md 在我们的 transform 里已经被替换成 JS，后面就不会再撞上。

三、html: false 是安全设置。 它让 Markdown 正文里的裸 HTML 标签不被渲染。博客作者是我自己，但这条开关能保证「以后如果开了把评论正文渲染成 Markdown」之类的功能，不会有人往里面塞 <script>。

两个 renderer 钩子

解析本身用现成的 markdown-it。真正需要自己写的是两处渲染逻辑，都是覆盖 renderer.rules。

标题：顺手把目录也收集了

每篇文章右侧那个目录（TOC），不是在浏览器里扫 DOM 生成的，而是在构建时从 token 里收集的：

为什么不在 HTML 生成之后用正则去补 id？因为正则不认识 Markdown 的结构。## 标题 里的行内代码、链接、加粗都会变成嵌套标签，正则要么漏要么错。token 是结构化的，从结构里取文本和层级才可靠。

makeSlug 里还要处理重名：同一篇文章里两个「为什么」不能都变成 #为什么，第二个得是 为什么-1。

图片：三件事一起做

正文里的图片都在这个钩子里处理，一次做完三件事：

第 3 条是这个站特有的坑：GitHub Pages 是子路径部署（/Blog/），Markdown 里写 /images/x.webp 到线上就少一层前缀，直接 404。所以在构建时把 config.base 拿到手，统一补上。

第 1、2 条就是性能优化那两项在正文里的落地 —— 图片优化不只是首页，正文里的图同样是大头。

用 Shiki，在构建时把代码块渲染成带 style 的 HTML，同时输出浅色和深色两套主题（靠 CSS 变量切换）。

它跑在 Node 里，所以语法文件、主题文件、正则引擎全都不会进客户端产物。代价是构建慢一点：加载语法和主题要一两秒，一次性开销。

1. 改文章必须重新构建部署。 没有「后台改完立刻生效」。 2. 构建时间随文章数量线性增长。 现在 10 篇无所谓，200 篇就要考虑缓存了。 3. 不能有「运行时才知道的内容」。 比如按读者时区显示日期，这种事在构建时就定死了，只能放到客户端补。

对一个个人技术博客来说，这三条都可以接受。但如果这是个有编辑后台的内容站，这个方案就不合适 —— 那种场景该用服务端渲染。

这个插件的真正收益不是「省了几百 KB」，而是把工作从「每个访客的浏览器」挪到了「一次构建」。前者乘以所有访问次数，后者只乘一次。'),
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'类型救我四次，也放过我两次',
     N'这个项目开了 strict，但真正拦住问题的不是 strict 本身，是几个具体的形状约定。被放过的两处，后来都补上了。',
     N'assets/img/cover-types.webp',
     7,
     '2026-03-09 00:00:00',
     N'这篇讲的是类型在这个项目里到底拦住了什么，以及那两个它曾经一声不响放过我的地方 —— 后来是怎么补上的。

数据库用 snake_case，前端用 camelCase，中间必然有一层映射：

mapRow 的返回类型是 Comment，少写一个字段（比如忘了 clientId）编译就过不去。这一层看着啰嗦，但它把「数据库字段改名」从「线上某个页面白屏」变成了「构建失败」。

二、可选字段逼你处理两个分支

乐观更新那一条评论有个 pending?: boolean：

因为它是可选的，任何读它的地方编译器都要求你考虑 undefined：

如果 pending 是 boolean 且有默认值，这两个判断都很容易被漏掉。漏掉的后果不是报错，是页面上出现 Invalid Date，或者删一条还没落库的评论时得到 404 —— 这类 bug 不崩溃、不复现、只在慢网络下出现。

defineProps<{ postSlug: string }>() 这种写法，用的时候感觉只是省了个运行时校验，其实它管的是调用方：

在文章详情页里，这个 postSlug 由路由参数传进来。路由参数的原始类型是 string | string[]（数组路由的情况）。如果不做一次收窄就直接当 string 传，TS 会拦住。

真正值钱的时刻是重构：我把评论区从一个页面复用到另一个页面时，忘了传 postSlug，编译直接报缺参数。没有它的话，这个错会在运行时表现为「评论存到了 undefined 这篇文章下面」。

四、查表返回 undefined

图片清单是一张 Record<string, ImageEntry>，用的时候必须先判断：

这里要坦白一句：写这段代码的时候，拦下它的是我的 if，不是类型。

那会儿 tsconfig 里只开了 strict，没开 noUncheckedIndexedAccess。也就是说 IMAGE_MANIFEST[raw] 的类型被推成 ImageEntry，编译器认为它一定存在 —— 而实际上任何不在清单里的图片都会返回 undefined。

我当初写这个 if 是凭经验。如果哪天我删掉它，编译器不会拦，运行时会抛 Cannot read properties of undefined。

补上的第一次：索引访问

上面那条就是。修法在 tsconfig.json 里加一行：

我一直拖着没加，理由是「它会让所有 arr[i]、obj[key] 都变成 T | undefined，得改一批地方」。

实际打开之后，编译错误只报了一处：

也就是说，那个「得改一批」的担心是凭印象估的。真正跑一遍的成本是补一个 ?? ''''。

顺手记一句：担心一件事的成本，和它真实的成本，经常差一个数量级。 先量再决定顺不顺手，不只是性能优化的道理。

补上的第二次：错误码是 string

调用方按 code 分支处理：

问题在于 code 的类型是 string。把 ''RATE_LIMITED'' 拼成 ''RATE_LIMTED''（少一个 I），编译器一句话都不说，而这个分支永远不会命中 —— 用户看到的是兜底的「请求失败了」，真实原因被吞掉。

现在收成了一个联合类型：

构造函数收 CommentErrorCode，拼错就是编译错误。顺带把一个隐式 bug 也关了：原来 default 分支写的是 error.code ?? ''UNKNOWN''，会把数据库的原始错误码原样传出去；现在一律归为 ''UNKNOWN''，页面只需要认识那九个值。

类型能证明什么，不能证明什么

三层，一层比一层弱：

一句实话：写类型最大的收益不是「少写 bug」，是改代码的时候不用靠记忆。改一个接口，编译器会把所有受影响的地方列出来给你 —— 这是它替我省下的时间。'),
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'仓库里存了 50 份 Lighthouse 报告，44.6 MB',
     N'同一份代码，Lighthouse 给过 90 分，也给过 98 分。一个数字没法定论，那就多测几次，把过程都留下来。',
     N'assets/img/cover-lighthouse.webp',
     8,
     '2026-03-18 00:00:00',
     N'第一次跑 Lighthouse，62 分。改了两行代码再跑，74 分。把这两行改回去，81 分。

那时候我以为是工具坏了。后来才明白：它每一次给你的都是一个估计值，不是一个测量值。

同一份代码，同一台机器，连跑五次，性能分能在 38 到 52 之间跳（优化前那一批），也能在 94 到 97 之间跳（优化后那一批）。差的不是代码，是每次跑的时候机器和网络的状态。

所以这个仓库的 perf/ 目录里现在躺着 50 份 JSON，一共 44.6 MB。这篇文章说的是为什么需要这么多。

我把同一批构建的三次、五次实测摊开：

「按需引入」那一批最能说明问题：90 和 98 是同一天、同一个构建、同一台机器跑出来的，中间只隔了几分钟。如果我只跑一次，我会得出「这一项让分数从 93 掉到 90」或者「涨到 98」这两种完全相反的结论 —— 而它们都不是真的。

FCP 也一样。同一份构建，我见过 630 ms，也见过 1,314 ms，差一倍。

1. 节流是模拟的。Lighthouse 不是真的把网络限速到 4G，而是按公式算「如果在这种网络下，这些资源需要多久」。模型的输入是你的机器此刻跑出来的时间，机器一抖，结果就跟着抖。 2. 机器负载。后台开着 Docker、编辑器、十几个浏览器标签，CPU 抢占会让主线程时间成倍波动。我后来会把本地 dev server 和之前的 Lighthouse 进程全部关掉再跑。 3. 缓存。第二次跑比第一次快，经常只是因为字体和图片已经在磁盘缓存里了。

五条，都是踩出来的：

1. 只测构建产物，不测 pnpm dev。dev 服务器不做拆分、不做压缩，那里测出来的数字没有参考意义。 2. 每次都清缓存。用一个全新的 Chrome 用户目录（--user-data-dir），跑完删掉。 3. 跑三到五次，取中位数。不报最好那次，也不报最差那次。 4. 关掉其他服务器。本地 preview、之前挂着的仿真服务，全部先停。 5. 把 JSON 原文存进仓库，不只记分数。

第 2 条是后来加的。之前我都是直接跑，跑出来的数字一次比一次好，我以为是优化的功劳 —— 其实是缓存。

Lighthouse 的分数会跳，但有一个东西不跳：字节数。

首屏请求了多少 KB、脚本多少 KB、图片多少 KB，这些是同一份产物、同一批请求下的固定值，跟机器负载没关系。我在优化过程中做的判断，基本都是看字节数做的：

- 图片从 30.6 MB 降到 901 KB，这个幅度不需要 Lighthouse 来确认。 - 反过来，懒加载那一项我测出「桌面省 0 字节」—— 如果只看分数，它在 77 和 93 之间动，我会以为它有用。

分数是给别人的一个汇总信号，字节数才是自己能拿来做决定的东西。

为什么要存 50 份 JSON

不是为了存档好看，是因为出问题的时候要能回去看是哪一项变了。

有一次 FCP 从 430 ms 变成 470 ms，分数从 97 掉到 94。如果只看这两个数，结论是「这一项优化导致了回归」。打开 JSON 对比才发现：JS、CSS、请求数完全没变，只有图片小了 149 KB；SI 涨了 36%，而 SI 在资源变少的情况下不该涨 —— 这是模型抖动，不是回归。

要是当时只留了一个分数，这个判断就做不出来，我就会把一项其实有用的改动回滚掉。

分数是估计值，字节数是测量值。 需要给人看的时候给中位数和区间，需要自己做决定的时候看字节。'),
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'一次部署，发布两个站',
     N'推一次代码，线上同时更新「优化前」和「优化后」两个站点。做法是同一份源码构建两次，一次发布。',
     N'assets/img/cover-one-deploy.webp',
     7,
     '2026-04-02 00:00:00',
     N'这个仓库推一次代码，线上会更新两个站点：

两个版本在同一个域名下、同一个产物里，所以同源、同一份 404 回退、同一次发布。

麻烦的地方不是「怎么构建两次」，而是让两个版本之间只剩性能这一个变量。

一、基线先留下来，优化在一项一项往上加

先有优化前的版本，然后一项一项加优化。这里唯一多做的一件事，是把两项都留在源码里。

所以仓库里并排放着两套实现：

第七项（图片质量）和第十项（原图不进产物）没有两套写法 —— 它们是构建配置和素材管理，跟着构建模式一起变。

两套实现长什么样、放在哪儿：

构建时二选一，由 vite.config.ts 里的一个 naive 分支决定走哪一套：

分支只做三件事：用 alias 把上面那几个文件换成基线版、给 markdown 插件传 naive: true（图片不生成 srcset、指回原图）、换 base 和入口 HTML。

页面上的每个字、每个间距、版本开关的位置，都是同一份源码渲染出来的 —— 因为基线和优化后共用同一套组件树、同一份样式、同一份内容。两版之间剩下的唯一差别就是「优化加没加」。

二、产物怎么合到一个站里

优化前那版落在 /Blog/naive/ 这个子路径下，三件事必须做对：

1. base 换掉。否则它引用资源时还去找 /assets/xxx.js，整页白屏。 2. 入口改名。优化前用的是另一个 HTML 入口（index.naive.html），放进目录前要改名成 index.html。 3. 各留一份 404.html。GitHub Pages 是纯静态服务器，直接访问 /articles/xxx 磁盘上没这个文件，靠 404.html 兜底，再由前端路由接管。

三、CI 里的完整步骤

一个 job、一个产物、一次上传：

1. pnpm build --mode ghpages —— 构建优化后 2. cp dist/index.html dist/404.html —— 优化后的 SPA 回退 3. pnpm exec vite build --mode naive —— 构建优化前，产物进 dist-naive/ 4. node scripts/copy-naive-images.mjs —— 把原始 JPG 拷进优化前产物（它们不在 public/ 下，否则会跟着优化后一起发布） 5. 改入口名、复制优化前自己的 404.html 6. mkdir -p dist/naive && cp -r dist-naive/. dist/naive/ —— 合进同一个产物 7. pnpm check:parity —— 两版一致性检查 8. 上传产物，发布

为什么在 CI 里构建而不是本地构建好提交上去：产物进仓库会让仓库越来越胖（这里还带着 35.7 MB 原图），而且产物和源码容易对不上 —— 改了源码忘了重新构建，线上就是旧的，没人会发现。

四、第 7 步是这条流水线真正的护栏

两个版本摆在页面上给人对比，前提是它们真的只差性能。这件事靠自觉不行，得让流程挡住。

scripts/check-parity.mjs 做的事：用 runner 自带的 Chrome 打开两个版本的同一条路由，去掉评论区（它读线上真实数据，谁先留言谁就不一样），逐字符比较正文文字，再比标题、导航、按钮这些结构签名；然后在 390px 的手机视口下把该点的都点一遍 —— 导航、卡片、主题开关、版本开关、登录、筛选。

22 条「路由 × 视口」全过才允许发布。有一条不一致，这次部署就失败。

宁可不发，也不发一个「差异不只是性能」的对照版。

GitHub Pages 只有根目录那份 404.html 会被用来兜底。所以手输 /Blog/naive/articles/xxx 这种深链接时，落地的是优化后那一版，由前端代码把地址送回 /Blog/naive/。

结果：从优化前首页点进文章正常，但在文章页按 F5 会回到优化前首页。

要修就得让优化前改成 hash 路由（/Blog/naive/#/articles/x），那两版的路由形态就不一样了 —— 又回到「差异不只是性能」。这条选择留着，写明在文档里。

一次 push、两次构建、一个产物、两个入口。难点从来不是「构建两次」，是让两个版本之间只剩一个变量，并且用一条自动检查把这件事钉死。'),
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'一条 preload 值多少毫秒',
     N'把预加载关掉再测一遍，LCP 差了 186 ms。顺便验证了一个我原本很自信的猜测，结果是错的。',
     N'assets/img/cover-preload.webp',
     6,
     '2026-04-20 00:00:00',
     N'首页 <head> 里有两条 preload：一张题图、一份正文字体。

写上它们的时候我并不知道它们值多少 —— 这是性能优化里最典型的一种「仪式感」：所有人都说要加 preload，加了就对了。

所以我把它们关掉，又测了一遍。

为什么题图需要预加载

这个站的题图是 LCP 元素。但它不是写在 HTML 里的 <img>，而是 Vue 组件渲染出来的。

这意味着浏览器的顺序是：下载 HTML → 下载并解析 JS → 执行 JS → 组件挂载 → 这时才发现有一张要加载的图 → 才开始下载。

在 HTML 里先声明一次，等于跳过前面四步，让图片请求早半个网络往返发出去。

media="(min-width: 900px)" 这个条件是为了窄屏：窄屏按 srcset 会选 800 那一档，预加载 1200 就是白下 1.6 倍的数据。

怎么做受控 A/B

不能拿线上版本去比历史版本 —— 中间隔着好多项改动，比出来的差值是所有改动的和。

做法是造两份产物，只差一件事：

1. dist/：正常构建。 2. dist-np/：复制一份，把 <head> 里那两条 preload 删掉，其它字节完全一致。

两份都用同一个静态服务器、同一台机器、冷缓存各跑三次。

关键在「只差一件事」。同一份代码改两次测两次，测出来的是「两次改动之和」；一次只改一个变量，测出来的才是那一项。

差 186 ms，约 13%。三次都很稳，两个区间不重叠 —— 这种结果比「中位数差一点、区间交叠」可信得多。

FCP 两边都是 743 ms，一动不动。

关掉之前我有个担心：preload 会抢占带宽，可能把首屏更关键的东西（CSS、JS）挤后，导致 FCP 反而变慢。

测完发现 FCP 一模一样。原因很直接：这条 preload 有 media 条件，桌面端确实会立刻开下载，但图片和 CSS/JS 走的是不同的连接，带宽也没紧张到要排队。

猜测错了也是结果。 如果我不做这个 A/B，我会在某个时刻把这个猜测说出来 —— 然后被追问一句「你怎么知道的」。

什么时候不该 preload

preload 的代价是「无条件提前下载」。所以三种情况下它是负资产：

1. 条件不成立的时候。 窄屏预加载 1200 档的题图，等于让浏览器多下一张用不上的图。所以要加 media。 2. 这一项不是关键路径。 字体有 400 和 700 两份，首页只用到 400；把 700 也 preload 就是白白多 29 KB。 3. 优先级会打架的时候。 如果一个页面有五六条 preload，浏览器反而不知道先下哪个，效果可能不如不写。

判断标准：这条资源是不是「要么不用、用就必须第一时间到」？ 是，才 preload。

这次 A/B 让我对「总分」更没有信心了。如果只看性能分：有 preload 那版和没有那版，在别的批次里都能落在 93–97 之间 —— 一次总分看不出 186 ms 的差别，但 186 ms 是真的。

所以顺序应该是：先做受控 A/B 拿到确定差值，再用总分描述整体状态。反过来做，就会一直在噪声里找信号。'),
    ((SELECT Id FROM dbo.Categories WHERE Name = N'技术'),
     N'首屏 29 MB → 1.3 MB：十项优化，前两项拿走了 98% 的收益',
     N'一个内容站从 29 MB 首屏降到 1.3 MB 的完整记录。每一步改了什么、哪几项其实没起作用、以及为什么分数不该只记一个数。',
     N'assets/img/cover-first-screen.webp',
     9,
     '2026-10-19 00:00:00',
     N'这个站做过一轮完整的性能优化，一共十项改动。首屏传输量从 29.2 MB 降到 1.3 MB，Lighthouse 的 Performance 中位数从 52 到 99。

优化前的版本还在线上（/Blog/naive/），点开可以直接对比。

前两项（图片转 WebP、加 srcset）拿走了 98% 的收益，后面八项加起来只降了 0.5 MB。这个分布我是做完才知道的 —— 动手之前我以为脚本才是大头。

第一步不是优化，是测量

动手之前，我先给当时的版本打了个 v0-naive 标签冻结下来。这样后面每改一项，都能把它和最新版本并排跑一遍，看这一项到底动了什么。

然后定测量口径，这部分比优化手段更影响结论：

1. 只测构建产物，不测 pnpm dev。开发服务器不做压缩、不做 tree shaking，那里测出来的数字没有意义。 2. 每次跑五遍，取中位数。单次分数会跳，后面有图。 3. 冷缓存。每次跑新建一个 Chrome 用户目录，跑完删掉。 4. 只测桌面（--preset=desktop）。这一篇的边界就到这里。

体积单位用十进制 MB（1 MB = 1000 KB）。Lighthouse 报告里显示的是 KiB（1 KiB = 1024 B），同一份数据换了个写法。

第一版报告按体积排完序，方向就清楚了：

图片占了 98%。这意味着不碰图片的优化，天花板只有 2%。

前两项：98% 的收益都在这

一、全部转 WebP

21 张 JPG，用 sharp 转成 WebP（质量 80），体积从 36.6 MB 变成 20.2 MB。

只降了 45%，比我预期的少。原因后来才想明白：瓶颈不在格式，在像素量。一张 3000×3750 的原图，就算换成最先进的编码，它携带的信息还是 3000×3750 那么多。

二、srcset + sizes（这一项才是关键）

真正的问题在这一步暴露：那张 3000px 宽的图，在页面上只占 325px 的格子。 浏览器不知道这件事，它老老实实下载了 3000px 的版本。

两个属性各管一件事：

- srcset 告诉浏览器「这个文件名有多宽」 - sizes 告诉浏览器「我会把它显示成多宽」

浏览器拿这两个信息算出「我到底需要多宽」，再从候选项里挑最接近的。这个决定发生在 CSS 布局之前，由预加载扫描器完成 —— 所以 sizes 写错，浏览器就会挑错档位，而且不会等你布局完再改主意。

这一步的效果：18.6 MB → 1.8 MB。

中间四项：一个真收益，两个零收益，一个修 bug

三、懒加载 —— 桌面省 0 字节

给非首屏图片加 loading="lazy"，桌面端首屏传输量一点没变。

原因很实在：Chrome 的懒加载阈值大约 1250px，而这个站首屏的 21 张图全在阈值以内，浏览器照下不误。所以这一项在桌面端省了 0 字节。

知道一项优化在什么条件下无效，比知道它有效难。所以这条我照实记着。

四、width / height —— 这一项修的是 CLS

CLS 从 0.548 掉到 0，靠的是给每张图补上真实宽高，CSS 里配 height: auto。

这两个属性不是为了排版，是给浏览器一个提前量：图还没到，它就知道该预留多高。没有这个，图片下载完成后会把下面的内容往下推 —— 那个「推一下」就是 CLS。

副作用值得记：补上宽高之后，首屏图片请求数从 21 掉到 9。因为 banner 预留了 1290px 的高度，把首屏以下的图推出了懒加载窗口。

五、路由级代码分割 —— 首页省 0 字节

把所有非首页路由改成 () => import()，入口包从 403 KB 降到 290 KB。

但首页的总传输量没变，因为首页本来就需要那些代码（登录态、Supabase）。这一项的真实价值是「别的页面首屏更快」，不是「首页更快」。

六、Element Plus 按需引入 —— 这里省了 200 KB

全站只用了 5 个组件（Button / Form / FormItem / Input / Pagination）。原来的写法是 app.use(ElementPlus)，全量注册 80 多个组件 —— 全量注册之后 tree shaking 就失效了，因为打包器没法确认「你没用到别的」。

改成逐个引入之后：

要估一个库的体积，别看 node_modules 有多大，看你的入口包里它占了多少。

后四项：都是小数，但都得做

- 七、图片质量收口：题图单独降到 q68，全站编码 effort 从 4 拉到 6。图片 0.92 MB，比上一版少 0.15 MB。 - 八、把登录态挪出首屏包：Supabase SDK 原来跟着首页加载（87 KB）。改成按需异步加载后，脚本从 0.2 MB 降到 0.15 MB。代价是登录态有 100 ms 左右的延迟，所以顶栏那块要预留固定宽度，否则 CLS 会回来。 - 九、预加载：给首屏关键的 chunk 加 modulepreload。本地做了开关对照（各跑三次），关掉时 LCP 中位数从 1,237 ms 变成 1,423 ms。 - 十、原图移出 public：仓库里那 21 张原始 JPG（35.7 MB）浏览器从来没下载过，但它们一直在部署产物里。移出去之后部署体积从 69 MB 降到 33.8 MB。这一项不改任何 Lighthouse 指标，改的是发布体积。

分数不是一个固定值

同一份代码、同一台机器，连跑五次：

优化前的版本 46–76 分（中位 52），现在 99–100 分（中位 99）。

慢版的分数比体积更不稳定：同样 28.6 MB，LCP 在 5.6–9.3 秒之间跳，分数就跟着 46–76 地跳。它的 CLS 也是两副面孔 —— 0.55 或 0.0003，取决于那张 3 MB 的题图赶在首屏第一次绘制之前还是之后到达。这就是没有宽高属性和没有 srcset 的样子：后果不由你决定，由网络当天的状态决定。

记下来的应该是区间加中位数，而不是某一次的好看数字。 有一次某项改完，分数从 97 掉到 94，我差点以为改坏了。查下来 JS、CSS、请求数一个没变，图片还少了 0.15 MB —— 那 3 分是噪声。

三项「托管层」的东西我没算进这十项

有几项经常出现在性能优化清单里，但这个站上没法量化，所以没有算：

1. CDN：GitHub Pages 本身就是 CDN，没有「开」和「不开」两个版本可比。 2. HTTP/2：同上，托管方固定开启。 3. 缓存策略：Cache-Control 由 GitHub Pages 决定，我改不了。

没有基线的优化，我不列为成绩。

如果重来一次，我会这么排

1. 先把「优化前」的版本冻结下来，不然没有回头对比的基线 2. 先量，按体积排序，别猜 3. 打最大的那头，打到打不动为止 4. 每改一项就测一次，否则不知道是哪一项起了作用 5. 把「没起作用」的那几项也记下来');
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'评论先上屏，再管它有没有发出去'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'工程实践')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'评论先上屏，再管它有没有发出去'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Vue')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'评论先上屏，再管它有没有发出去'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Supabase'));
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'让 Markdown 在构建的时候变成 HTML，别让浏览器去做'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Vite')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'让 Markdown 在构建的时候变成 HTML，别让浏览器去做'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Markdown')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'让 Markdown 在构建的时候变成 HTML，别让浏览器去做'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'工程实践'));
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'类型救我四次，也放过我两次'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'TypeScript')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'类型救我四次，也放过我两次'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'工程实践'));
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'仓库里存了 50 份 Lighthouse 报告，44.6 MB'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'性能优化')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'仓库里存了 50 份 Lighthouse 报告，44.6 MB'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Lighthouse')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'仓库里存了 50 份 Lighthouse 报告，44.6 MB'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'工程实践'));
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'一次部署，发布两个站'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'部署')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'一次部署，发布两个站'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'GitHub Actions')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'一次部署，发布两个站'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'工程实践'));
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'一条 preload 值多少毫秒'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'性能优化')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'一条 preload 值多少毫秒'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Lighthouse')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'一条 preload 值多少毫秒'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'预加载'));
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'首屏 29 MB → 1.3 MB：十项优化，前两项拿走了 98% 的收益'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'性能优化')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'首屏 29 MB → 1.3 MB：十项优化，前两项拿走了 98% 的收益'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'图片优化')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'首屏 29 MB → 1.3 MB：十项优化，前两项拿走了 98% 的收益'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'Lighthouse'));
GO

-- 旅行
INSERT INTO dbo.Posts (CategoryId, Title, Summary, CoverUrl, ReadingMinutes, PublishedAt, Body) VALUES
    ((SELECT Id FROM dbo.Categories WHERE Name = N'旅行'),
     N'沿着海岸线走了一趟：照片和一点记录',
     N'出片不多，但有几张自己挺喜欢。顺带说说这些大图是怎么压到不拖慢页面的。',
     N'assets/img/cover-coastline.webp',
     4,
     '2026-01-05 00:00:00',
     N'出发那天是阴天，海是灰的。本来以为白跑一趟，结果走到下午四点多，云开了一条缝，光正好打在礁石上。

拍得不多，一天下来两百来张，最后留下十几张。都放在下面了。

六点多到的海边，雾还没散。远处那几块礁石只能看出个轮廓。

*六点四十，雾没散，礁石只剩轮廓。*

再往前走了一段，浪开始大起来。快门压到 1/500 才勉强抓住水花。

*快门 1/500，光圈 f/8。*

中午的光是最难拍的：天顶光把海面打成一片白，礁石的纹理全丢了。这段时间基本没出片，干脆坐着看了会儿海。

*正午，海面反光过曝，这张纯粹是记录。*

倒是岸边那条小路有点意思，从上面看下去像一道被拉长的线。

四点多，云开了一条缝。这是这一天唯一值得等的东西——斜射的光把礁石的层次全打出来了，浪花溅起来的地方能看见水雾。

*这就是等了两个小时的那一下。*

照片放完了。下面这几张是随手拍的，构图一般，但当时的光挺舒服。

关于这些照片的另一个话题

这个站点的照片是原始尺寸的 JPG，一张一到三兆。这件事本身没什么，问题在于它们曾经全部塞在首屏。

- 转成 WebP，质量 80，体积大约降到原来的三分之一 - 生成多档宽度，用 srcset 让每种屏幕只下载它真正需要的那一档 - 首屏之外的图片全部 loading="lazy" - 每张图都写上 width / height，避免加载完成时把下面的内容挤下去

做完之后，这一页的首屏传输量从 26 MB 降到 280 KB。

把旅行照片放进一个技术博客，本来只是想给页面加点真实的大图——毕竟没有真图，图片优化这一项根本测不出数据。

但写着写着发现这样也挺好：一个只有技术文章的站点，看起来会很干。');
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'沿着海岸线走了一趟：照片和一点记录'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'摄影'));
GO

-- 行业观察
INSERT INTO dbo.Posts (CategoryId, Title, Summary, CoverUrl, ReadingMinutes, PublishedAt, Body) VALUES
    ((SELECT Id FROM dbo.Categories WHERE Name = N'行业观察'),
     N'义齿加工厂的生意是怎么跑的：一张订单要过多少道手',
     N'从诊所取模到成品寄回，一单义齿要经过下单、收模、设计、生产、质检、出货六道环节，每一道都会改变交期。',
     N'assets/covers/dental-lab-business.webp',
     4,
     '2026-12-05 00:00:00',
     N'义齿加工厂做的是 B2B 生意：客户不是病人，而是诊所和医院。诊所把病人的牙模或口内扫描数据寄过来，工厂做好牙冠、牙桥、活动义齿、正畸件，再寄回诊所。

一张订单要过六道手：下单与确认、收模与登记、设计（CAD）、生产（切削、打印、铸造、上瓷）、质检、出货。任何一道卡住，交期就要改。

所以这类工厂真正难管的不是“会不会做”，而是“同时在做的几百单，每单到哪一步了、会不会延期、出了返工怎么追溯”。这正是订单跟踪与生产管理系统存在的理由。');
GO

INSERT INTO dbo.PostTags (PostId, TagId) VALUES
    ((SELECT Id FROM dbo.Posts WHERE Title = N'义齿加工厂的生意是怎么跑的：一张订单要过多少道手'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'义齿加工')),
    ((SELECT Id FROM dbo.Posts WHERE Title = N'义齿加工厂的生意是怎么跑的：一张订单要过多少道手'),
     (SELECT Id FROM dbo.Tags WHERE Name = N'订单跟踪'));
GO

-- 点赞/浏览量：界面不展示，值保持 0，不造假数据
INSERT INTO dbo.PostStats (PostId, LikeCount, ViewCount)
SELECT Id, 0, 0 FROM dbo.Posts;
GO
