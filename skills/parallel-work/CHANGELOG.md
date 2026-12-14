# Changelog

All notable changes to `parallel-work` are documented here. Format follows Keep a Changelog.

## [1.1.2] - 2026-12-14

### Changed

- **展示名从「并行工作区」改为「多任务管理师」，tagline 同步重写。** 上一版（1.1.1 及之前）的展示名直接把内部术语搬上了货架：「幂等」「基线」「并行」「总纲」「线路」这些词，我因为读过 SKILL.md 所以一眼就懂，但**用户没读过，看到只会懵**。用户原话是「文档体检是啥意思，不能是产品文档管理师之类的？」——问题成立。
- **新口径**：名字里必须有**用户日常会说的动作词**（管理 / 部署 / 检查 / 审查），后面跟角色词；七个 skill 成一套，而不是七个互不相干的条目。tagline 改为**用户的原话痛点**，不堆术语。
- 展示名与 tagline 的单一真源仍在 `SKILL.md` 的 `metadata`（`display_name_zh` / `display_name_en` / `tagline_zh` / `tagline_en`），`marketplace.json` 的 `displayName` 由门禁断言与之一致。上架 WorkBuddy / 腾讯 SkillHub 时照抄。
- README 标题同步改为 `# parallel-work（多任务管理师）`。

## [1.1.1] - 2026-12-14

### Changed

- **加展示名字段（`metadata.display_name_zh` / `display_name_en` / `tagline_zh` / `tagline_en`），作为各市场上架时的单一真源。** 背景：Agent Skills 开放标准里没有 `display_name`，`name` 又强制 ASCII kebab-case，所以中文展示名不可能靠 `name` 实现，只能按渠道分头处理。本 skill 的展示名定为「并行工作区」，按 121 条 WorkBuddy 市场条目实测的高安装量规律取的（对象+动作、4–6 字、不带品牌前缀、无重名）。上架 WorkBuddy / 腾讯 SkillHub 时直接抄这些值，不要另起名字。
- README 标题加中文名（`# parallel-work（并行工作区）`），并在「上手」节补一行市场安装命令——纯英文标题与缺失的安装行都会降低转化。

## [1.1.0] - 2026-12-11

### Added

- **`references/resource-isolation.md`：端口与本地资源隔离。** worktree 只隔离文件与索引，**端口、测试库、缓存目录、socket 全在它管辖之外**，并行时表现为"随机失败、报错与真实原因无关"。要点：① 一任务一端口段，端口按 `task-id` 确定性推出、走环境变量下发，**不改源码里的端口常量**（并行时每个会话都会改同一行，合并必冲突，且该冲突与业务意图无关）；② 配置项写了却不生效时，先查有没有更晚执行的钩子在**整体覆盖**——实测案例是上游插件的 `config` 钩子重写 `server`，只合并 `host`/`fs`/`watch` 而 `port` 被排除，修法是 `enforce: 'post'` 再落一次；③ **改配置后必须逐场景实测**（缺省 / 指定 / 被占用顺延），只测缺省等于没测——缺省值与硬编码值相同时两种实现看起来一模一样；④ 断言"实际端口 == 期望端口"，不是"进程起来了"（端口错了也能起来，连上别人的服务）。
- **`branch-lifecycle.md` 新增 §五「tag 必须落在主线祖先上」。** 并行任务最隐蔽的遗留物不是没人管的分支，而是**打在了任务分支上、从未进入主线的 tag**：tag 还在，但"已发布"这件事失去主线依据；任务分支被 rebase 或丢弃后，它指向一个孤立提交，而表面完全正常。给出三条拓扑命令与**第四件前提**（`rev-parse --is-shallow-repository` 必须为 `false`，否则前三条全在说谎）；并把「等价」的判据写死为**代码目录 `git diff --stat` 为空差异**——"大概是同一件事"在审查里等于没判。
- `SKILL.md` 的 Workflow 插入 Step 4「补齐环境并占用端口」（含 `lsof` 占用自检，要求打印占用进程与 cwd），原 Step 4–6 顺延为 5–7；收口步骤补「打过 tag 的先验它在主线内」。

### Changed

- Core Principles 第 6 条从"环境自带"扩为"环境自带，端口自占"。
- `coordination.md` 新增「资源抢占与台账的关系」：台账同时是**端口的分配依据**，端口偏移由 `task-id` 推出，换会话时不必重新猜。
- frontmatter `description` 补触发词：端口占用、端口冲突、tag 不在主线。

## [1.0.1] - 2026-12-08

- **命中触发场景必须先加载本 skill**：frontmatter `description` 追加「命中上述触发词必须先加载本 skill」，Workflow 开头补一条执行提醒，避免只知道触发词、却没把 skill 加载进会话就凭经验开工。
- 随包安装分发：用户级与项目级副本都能看到这条规则；不改 skill 的边界与方法论。

## [1.0.0] - 2026-12-07

### Added

- 初始版本：多分支 / 并行会话 worktree 规范。
- `references/branch-lifecycle.md`：分支命名、基线、同步、合并与删除判据。
- `references/worktree-guide.md`：隔离边界、目录约定、环境补齐与反模式。
- `references/coordination.md`：任务台账、会话交接、与版本号抢占的关系。
- `assets/session-handoff.md.tpl`：会话交接块模板。
- `scripts/task-worktree.sh`：`new` / `list` / `status` / `close` 四个子命令，幂等且拒绝关闭脏工作区。
- `scripts/test-task-worktree.sh`：临时 bare 仓库端到端自测。
