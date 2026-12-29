# AGENTS.md — 本仓库（芸编 yunbian）的 AI 协作规则

> 先读这份，再动手。本仓库是 **skill 仓库**，不是业务代码仓库；产物是"可被 AI 加载的能力包"。

## 0. 边界（最高优先级）

| 动作 | 默认 | 允许条件 |
|------|------|----------|
| 读取/分析任意 skill 文件 | ✅ 自由 | — |
| 修改 `skills/*/references/*.md`、`assets/*.tpl` | ✅ 自由 | 改完必须跑 `./scripts/verify.sh` |
| 新增 skill 目录 | ✅ 自由 | 按 `docs/新增-skill-规范.md` |
| 修改 `SKILL.md` 的 `name` 字段 | ❌ 禁止 | 会导致已安装副本失效；改名视为新 skill |
| 删除/重命名已有 skill 目录 | ❌ 禁止 | 需人工确认并同步 `CHANGELOG.md` 的 BREAKING 说明 |
| 提交 / 打 tag / 推送 | ⚠️ 先说明再执行 | 人工确认后用 `./scripts/release.sh repo-vX.Y.Z`（幂等，可重跑） |
| 在模板里写死具体项目名/路径/凭证 | ❌ 禁止 | 用 `{{PROJECT_NAME}}` 或 `<!-- TODO -->` |

**行为协议**：不确定是否破坏兼容性时先问；改完模板必须验证生成结果（初始化到临时目录 + 跑校验），不能只看模板文本。

## 1. 仓库概述

仓库名 **芸编**（目录 `yunbian/`）：古人以芸香辟书蠹，书卷雅称芸编——取"藏卷"之意。

存放可复用 AI Skill。每个 skill 自包含：`SKILL.md`（入口 + 触发条件）→ `references/`（方法论）→ `assets/`（可复制模板）→ `scripts/`（自动化）。

当前收录 7 个 skill（`verify.sh` 会核对这里的版本与各自 `VERSION` 一致）：

| Skill | 版本 | 职责 |
|-------|------|------|
| `eng-workflow` | 2.0.4 | **仓库任何改动的流程总纲与路由层（单专业动作让给下面对应 skill，本 skill 只管阶段/门禁/谁确认）** + 工程文档体系 + 人机协同交付流水线 + **阶段技能注册表（到哪步调哪个 skill、怎么注册安装，含环境提升线路落点）** + 视觉方案规范 + 视觉资源目录 + 版本号抢占注册表 + 常驻上下文体量围栏 + 跨版本审查机制（S10-R）与三份基线 + 存量项目接入 + 版本自检 + 骨架版本台账 + 在线站点骨架 + **流程门禁 git hook（分支/版本号/登记三项硬拦）** + 故障排查手册 |
| `release-ops` | 1.1.2 | 幂等发版 + 补推分支 + CAS 占号 + **号段启用即须登记** + 回滚决策 + 灰度放量；被 WORKFLOW S6.5 引用 |
| `code-review` | 1.1.2 | A/B/C 分级审查 + 四层触角 + **第 5 层合并语义（单分支全绿 ≠ 合并后全绿）** + 留痕 + G3/G7 门禁意见；被 WORKFLOW S3/S7 引用 |
| `parallel-work` | 1.1.2 | 一任务一分支一 worktree + 本地台账 + **端口/本地资源隔离** + **tag 落点校验** + 会话交接与清理；不抢版本号，与发版占号是顺序关系 |
| `env-promotion` | 1.0.3 | 开发→测试→预发→生产的分支拓扑与提升线路：每条边的准入与签核、hotfix 回灌、漂移检查；不抢号、不打 tag |
| `doc-audit` | 1.0.2 | 文档体系审查：**判据 → 结构/规模扫描 → 断链三类归因 → 号段与版本治理核对 → 结论分级留痕**；只记台账不动手 |
| `ui-baseline` | 1.0.2 | 界面基线：**强制视口 + 自证断言 + 图与数同源 + 命名归档 + manifest 合并 + dif 判读**；只出证据，不修界面 |

**skill 边界**：`eng-workflow` 管落点与工序门禁，其余五个管"某类活动怎么做"，靠 `WORKFLOW.md` 引用而非复制方法论——复制即双真源。`code-review` 审单个改动的正确性（含合并语义），`doc-audit` 审文档体系本身有没有与仓库脱钩，`eng-workflow` 的 S10-R 审跨版本累积腐化，三者不可互相替代。`parallel-work` 管任务空间如何开与收；涉及发版时必须先按 `release-ops` 占号，再开 worktree——worktree 不隔离 `refs`，替代不了占号。 `env-promotion` 管“代码沿哪条边走到生产、要不要回灌”，不定义门禁本身；`ui-baseline` 只提供可复现的界面证据，不判修不修。四类活动按 **开空间（parallel-work）→ 提升（env-promotion）→ 占号打 tag（release-ops）** 的顺序衔接，`code-review` 在提升边上提供审查结论，`doc-audit` / `ui-baseline` 作为审查的取证手段在需要时接入。

## 2. 目录结构

```
skills/<name>/
├── SKILL.md          # 必须：frontmatter(name/description/version) + 使用流程 + Bundled Resources
├── VERSION           # 必须：语义化版本
├── CHANGELOG.md      # 必须：本 skill 的变更记录（仓库真源，不进分发包/安装副本）
├── references/       # 方法论（为什么这么做、怎么定制）
├── assets/           # 可复制模板（.tpl 保留占位符）
└── scripts/          # 可执行脚本（初始化/校验/同步）
```

## 3. 关键约定

1. **单一真源**：同一信息只写一处。`SKILL.md` 只放"何时用、怎么用、资源在哪"，细节放 `references/`；`references/` 不重复粘贴模板正文，模板只在 `assets/`。
2. **模板必须可生成**：`.tpl` 里的相对链接、目录结构、`{{占位符}}` 必须能被 `init_doc_system.py` 正确落地。改模板后必须实测。
   - 涉及 `--mode lite` 跳过的目录时，用 `{{#full}}…{{/full}}` / `{{#lite}}…{{/lite}}` 条件块给出两种表述（**须写在同一行内**，详见 `skills/eng-workflow/references/doc-templates.md`「模板语法」）。
   - 涉及视觉方案与 `docs/assets/` 的表述，还要用第二维 `{{#ui}}…{{/ui}}` / `{{#noui}}…{{/noui}}` 包住（项目形态，对应 `--ui`）。两维正交、可嵌套，如 `{{#ui}}{{#full}}…{{/full}}{{/ui}}`；解析是栈式的，嵌套合法。
   - 验收：full 与 lite 两种模式各跑一遍 `init` + `verify`（`--mode` 必须配对），涉界面与 `--ui no` 各一遍，full 产物须与改动前逐字节一致。别手工把 `{{#ui}}` 拆到多行——条件块必须在同一行内闭合，跨行会直接报错。
   - **索引必须真的链到子文件**：目录 `README.md` 里列文件时用 `[名称](./文件.md)`，不要只写行内代码 `` `文件.md` ``。行内代码在在线站点里不可点击，且会让该文件成为孤儿（`verify` 新增的孤儿检测会报）。
   - **每条新产物都要被索引**：模板新增文件时，同步在对应 `README.md` 加一行链接，否则 `init` 出来的骨架自带孤儿文档。
3. **版本三段**：skill 的 `VERSION` / `SKILL.md` frontmatter `version` / `CHANGELOG.md` 最新条目三者必须一致。
4. **不跨 skill 依赖**：一个 skill 目录复制走就能独立工作。
5. **中文交付**：文档默认简体中文；代码/命令/字段名用英文。

## 3.5 分支与发版线路（本仓库自己的拓扑）

> 这一节回答「代码从改到发布沿哪条边流动」。方法论的通用形态在 `env-promotion` skill 里，这里只写**芸编实际采用的那一条**，不放通用论述——复制方法论即双真源。

**选型结论：trunk-based，单条长命分支 `main`。**

理由是**部署能力决定线路**，而不是偏好。本仓库的产物是 skill 包，不是跑在服务器上的服务：`.github/workflows/` 只有 `verify.yml`（校验）与 `release-meta.yml`（建 Release），**没有测试环境、没有预发、没有生产部署**。既然没有任何环境去消费 `develop` / `release` 分支，套简化 GitFlow 只会凭空多出两条长期不同步的空转分支——那正是历史上"tag 和 main 看着不一条线"的温床。

### 分支职责

| 分支 | 生命周期 | 用途 | 谁能推 |
|---|---|---|---|
| `main` | 永久 | 唯一真源，**任意提交都可发布** | 维护者；单人阶段可直接 commit，须先过本地门禁 |
| `feat/<主题>` | ≤3 天 | 单个改动 | 作者自行推 |
| `fix/<主题>` | ≤1 天 | 缺陷修复 | 作者自行推 |
| `docs/<主题>` | ≤1 天 | 纯文档 | 作者自行推 |

- 一律**从 `main` 切出**，向 `main` 合回。不建 `develop`、不建 `release/*`、不建 `hotfix/*`——没有环境承载它们。
- **短命**是硬要求：超过 3 天说明改动该拆，或这条线走错了。并行任务用 `parallel-work` 开独立 worktree，不要让两条线在同一工作区交替改。
- 分支名与 `parallel-work` 的台账 topic 保持一致，便于 `task-worktree.sh status` 对上号。

### 合并线路

```
feat/xxx ──PR──> 四道门禁 ──squash──> main ──release.sh──> tag repo-vX.Y.Z ──> Release
```

**一律 squash 合并**，理由：本仓库的 `CHANGELOG` 是发版真源，一个 tag 对应一条可读的变更；若保留分支上的 WIP 提交，历史会被"修个错字""再补一下"淹没，`git log` 失去追溯价值。squash 后一个提交 = 一个完整意图 = 一条 CHANGELOG 条目。

**不 rebase 已推送的 `main`**，不改写公共历史。

### 门禁（合并前必须全绿）

1. `./scripts/verify.sh` — 0 错 0 警
2. `./scripts/test-install.sh` — 全过（改 `install.sh` 时还需反向验证断言会红）
2b. `./scripts/test-install-remote.sh` — 全过。**改 `install.sh` 或 `install-remote.sh` 时必须一起跑**：`install-remote.sh` 复用前者，前者的返回码语义变化会直接让首装链路失败（`repo-v1.1.55` 的 rc=1 bug 就是这么暴露的）
3. `python3 scripts/verify-changelog.py` — 通过
4. CI `verify` 工作流 — 绿（若走了 PR；直接推 `main` 时由推送后的 CI 兜底）

> **准入先于合并**：门禁在合入 `main` **之前**跑完，不是合进去之后再补。`main` 恒可发是这条线路的前提，合并后才发现红灯等于把不可发布状态写进了主线。

**单人维护的现实约束（重要，别把规矩写成做不到的事）**：本仓库目前是单人仓库，`main` 分支保护**未开启**，协作者只有维护者本人。因此：

| 场景 | 做法 |
|---|---|
| 日常小改动（单人） | 允许**直接提交到 `main`**，但提交前必须本地跑完上面 1–3 项；推送后 CI 兜底 |
| 并行多任务、或改动互相干扰 | 走 `parallel-work` 开独立 worktree + 短命分支，仍可直接合并到 `main`，不必等 PR |
| 需要留审阅记录 / 多人协作 / 改动风险较高 | 开 PR，让 CI 在 `pull_request` 上跑一遍再合并 |

**约束是"门禁不能跳过"，不是"必须走 PR"**。等将来加了协作者、或 `main` 开启保护，再把"必须 PR"升级为硬要求——届时同步改这一节，不要只改 GitHub 设置而让文档失真。

### tag 与版本

- tag 必须是 **annotated**，一律用 `./scripts/release.sh`（幂等，禁止手写 `git tag -a`）。
- **tag 打在承载变更的那个提交上**，不要单独为发版再补一个"只改 CHANGELOG"的提交后打 tag。反例：`repo-v1.1.27` 打在 `5211de8`（内容仅 CHANGELOG），从图上看就像 tag 飘在代码之外。
  - 正确做法：功能提交里**同时**写 `CHANGELOG` 条目与 `VERSION`，一次提交同时承载代码与记录，tag 落在此提交。
- **版本号只增不跳**，且每次递增都要有对应 tag。历史遗留的 `v1.1.7/8/9` 断档是当时三次改动攒成一次提交所致，已在 `CHANGELOG` 申明，**不补标**（补标会让三个 tag 指向同一提交，更乱）。
- 已发布的 tag **永不移动、永不复用**；发错了就往前发新版本。

**这一节由 `verify.sh` §4e 机器校验，不只是文本约定。** 它逐个判断 `repo-v*` tag 是否是 `main` 的祖先，漂移的会被逐个点名并计为错误。为什么需要这条：此前 `verify.sh` 里关于线路的检查（§4c）只断言 **AGENTS.md 里写了 `trunk-based`/`squash`/`annotated` 三个词**——规则存在 ≠ 事实成立，tag 被挪到别的分支而文档一字未改时，门禁照样全绿。这正是「tag 和 main 不在一条线上」能长期无人察觉的原因。

两个实现细节值得记住：

- **浅克隆下必须跳过。** `merge-base --is-ancestor` 依赖完整历史，被 `--depth` 截断后会把**早在主线内的老 tag** 判成「不在 main 上」（§3.5 记过这个假象）。CI 的 checkout 默认 `fetch-depth: 1`，因此在 CI 上这条只输出一条说明。在假象上报警比不报更糟——人会顺着错误结论去改分支模型。
- **detached HEAD（无本地分支）时必须跳过。** `repo-v1.1.44` 发布时实测：由 tag 触发的 CI 双平台齐红，报「刚打好的新 tag 不在 origin/main 祖先链上」。原因是那个 job 检出的是**该 tag 的快照**（detached），其中 `origin/main` 还停在推送 tag 那一刻的状态（`main` 的 push 它还没看到），新 tag 于是成了"未来提交"；而且即便检出完整历史，单快照也**无权判断 tag 相对 main 的位置**。这条判断的正确产地是完整的本地仓库，CI 的职责是跑 `test-tag-lineage.sh` 验断言本身。
  - **判据用「HEAD 是否附着在分支上」，不要用 `$CI` 环境变量。** 曾用 `$CI` 做判据，结果 CI 里跑回归测试时临时仓库继承 `CI=true`，把「该报的必须报」那一半断言全绕过了（v1.1.45 双平台齐红）。**判据要跟着判断的前提走，不要跟着环境变量走**——`$CI` 说的是"在哪跑"，不是"能不能判"。
- **基准取本地 `main` 与 `origin/main` 中较新的那个，不是无脑取远端。** `release.sh` 打完 tag 后如果还没跑 `push-main.sh`，本地已含该 tag、远端还停在上一版；此时拿远端当基准会把刚打好的 tag 判成「还没合回主线」。那是最危险的误报——它出现在发版的中间态，而人正忙着发版，最可能顺手把它关掉。
- **只判 `repo-v*` 号段。** 别的号段（`docs-v*` 等）由各自规则管，一律套 main 祖先会误伤。

回归测试：`./scripts/test-tag-lineage.sh`（17 条，已接入 CI 与 `verify.sh`）。

### 看得懂历史的两个提醒

`git tag --sort=creatordate`（GitHub Tags 页用的排序）与提交拓扑顺序**不是一回事**。要判断 tag 相对于 `main` 的位置，用拓扑而非时间：

```bash
git log --graph --oneline --decorate -15          # 看结构
git rev-list --count <tag>^{}..main               # tag 落后 main 几个提交
git merge-base --is-ancestor <tag>^{} main && echo "在主线内"   # 是否祖先
```

**第三条：先确认不是浅克隆，否则上面三条命令全在说谎。**

```bash
git rev-parse --is-shallow-repository   # 必须输出 false
```

浅克隆（`.git/shallow` 存在）会把 graft 边界点当成"根提交"，于是 `rev-list --count` 把每条线都算成很短、`merge-base` 直接找不到公共祖先。本仓库实测踩过：`.git/shallow` 里堆了 5 个边界点（含当时的 `HEAD`），`git rev-list --count HEAD` 返回 **1**，`--is-ancestor` 对早在主线内的老 tag 判 **false**——看起来像"历史全断了"，实际只是本地视图残缺。

修复：**只用 `git fetch --unshallow`**。

```bash
git fetch --unshallow origin
git rev-parse --is-shallow-repository   # 应变 false
git rev-list --count HEAD               # 真实提交数
git fsck --connectivity-only            # 无 missing 即可（dangling 属正常）
```

> **⚠️ 不要用「备份后删掉 `.git/shallow`」这一招。** `repo-v1.1.34` 曾把这写成推荐做法，`repo-v1.1.36` 已实测证伪：**删掉标记不会补齐对象**。父对象不在本地时，`HEAD` 会变成一个孤立根提交，`git rev-list --count HEAD` **仍是 1**，而全部 tag 瞬间变成「不在 main 上」——比修复前更糟，且 `fsck` 只报 dangling、**一声不响**。`rev-list --count` 返回 1 与「历史真的只有 1 个提交」看起来一模一样，所以判断"能不能删"只能靠 `fetch --unshallow` 先补对象，不能凭"本地看着挺全"就删。

`--unshallow` 在别的会话同时读写该仓库时会报 `shallow file has changed since we read it`——那是并发写冲突，不是网络问题，等对方结束再重试。

**更根本的事：先查清是谁在把仓库变成浅克隆。** 本仓库实测的真凶是 `skills/eng-workflow/scripts/skill_selfcheck.sh`——它为了比对上游版本，对**来源仓库自己**执行 `git fetch --depth 1`。于是 `verify.sh` 每跑一次，仓库就从 46 个提交掉回 1 个，而 `verify.sh` 自己 rc=0、0 错 0 警。**一个只读的版本比对，无权改写别人的历史视图**。该脚本已改为：本地 `origin/<branch>` 有值就直接用、不联网；确需更新时用**不带 `--depth`** 的定向 fetch。所以现在的正确顺序是：先 `--unshallow` 修好，再确认 `verify.sh` 跑完仍是 `false`——若又变回 `true`，说明还有别的地方在偷偷 `--depth`。

## 3.6 Skill 加载规则（先调用再执行）

> 上一节的分支/发版线路是本仓库实际采用的结论；通用方法论原文在对应 skill 里。命中下列场景时**先调用 skill 再动手**，不要只凭 `AGENTS.md` 摘要或既有经验跳过——本仓库实测过「关键词出现过，但一次都没加载」的情况。

| 场景 | 先调用的 skill |
|------|----------------|
| 代码审查 / PR / review / 合并前检查 / G3、G7 门禁怎么审 / 语义冲突 / 两侧单跑全绿合并红 | `code-review` |
| 发版 / 打 tag / 推版本 / 版本号冲突 / 回滚 / 灰度 / hotfix / 新开号段 / 号段登记 | `release-ops` |
| 分支模型 / 环境提升 / 预发 / hotfix 回灌（需取通用方法论时） | `env-promotion` |
| 多分支 / 开分支 / 并行会话 / worktree / 工作区隔离 / 端口占用 / tag 不在主线 / 交接与清理 | `parallel-work` |
| 文档审查 / 梳理文档 / 文档过时 / 断链 / 目录过大 / 号段登记核对 | `doc-audit` |
| 界面基线 / 界面截图 / 截图存档 / 多视口 / 视口宽度 / 横向溢出判定 / UI 回归 | `ui-baseline` |

- 一条任务命中多个时**按顺序全部调用**：开空间（`parallel-work`）→ 提升（`env-promotion`）→ 占号打 tag（`release-ops`）；`code-review` 在提升边上给出审查结论。边界见 §1「skill 边界」。
- 本仓库已定 trunk-based，§3.5 是唯一真源；加载 `env-promotion` 只为取通用方法论，**不得据此推翻 §3.5，也不得把方法论抄回本文件**。
- skill 调用后才进入会话上下文，不是常驻；换新会话要用时重新调用。

### 3.7 装了骨架的项目：流程是有执行力的

`eng-workflow` 1.15.0（当时名为 `eng-doc-system`）起，生成的项目带三个脚本装进 `.git/hooks/`：`pre-commit` 拦「在 main 上提交」和「提交信息没有 `vX.Y.Z`」，`pre-push` 拦「推送未登记的 tag」。所以在那类项目里，**直接 `git commit` 到 main 会被拒绝**——这是设计如此，不是环境坏了。提交请用 `./scripts/commit.sh -m "…（vX.Y.Z）"`，原因见该 skill 的 `AGENTS.md` §8.3（简版：pre-commit 时 git 还没写 `COMMIT_EDITMSG`，有些 git 根本不把消息传给 hook，直接 `git commit` 会让版本号检查读不到消息而失效）。

**本仓库自己目前没有装这个 hook**（它是骨架产物，不是仓库自带脚本）。要不要给芸编仓库也装，是需要单独决定的事——装了之后本仓库所有提交都得带版本号、且不能直提 main。

## 4. 常用命令

```bash
# 安装/更新本仓库 skill 到用户级（顺带写 .install.json 记录来源）
./scripts/install.sh eng-workflow

# 副本是否落后于本仓库（退出码 10 = 有更新）
bash skills/eng-workflow/scripts/skill_selfcheck.sh

# skill 包自检（结构 + frontmatter + README 引用 + 市场资产）
./scripts/verify.sh

# 单 skill 打 zip（体检 SKILL/README/LICENSE/VERSION + 版本号交叉校验）
./scripts/pack-skill.sh code-review
./scripts/pack-skill.sh eng-workflow --dry-run   # 只体检不打包
./scripts/test-pack-skill.sh                       # 打包回归（形态/必需文件/拦截）
./scripts/test-display-name.sh                     # 展示名同源回归（漂移/缺中英名/缺 displayName）

# 打 tag + 推送（幂等；消息自动取自 CHANGELOG 对应条目，条目首句以冒号结尾时会拼上其子项）
./scripts/release.sh repo-vX.Y.Z --dry-run   # 先看计划
./scripts/release.sh repo-vX.Y.Z             # 打 tag + 推 tag
./scripts/push-main.sh --dry-run             # 看分支推送计划
./scripts/push-main.sh                       # 推 main（release.sh 不推分支，必须补这一步）

# release.sh 的回归测试（本地 bare 仓库，不碰网络）
./scripts/test-release.sh

# tag 是否都在 main 祖先链上（§4e）的回归测试
./scripts/test-tag-lineage.sh

# CHANGELOG 结构校验（标题 / 倒序 / 日期 / 条目 / tag 对应）+ 校验器自测
python3 scripts/verify-changelog.py
./scripts/test-changelog.sh

# 端到端验证某个 skill 的初始化产物（在临时目录，不污染仓库）
TMP=$(mktemp -d)
python3 skills/eng-workflow/scripts/init_doc_system.py "$TMP" --name 演示
python3 skills/eng-workflow/scripts/verify_doc_system.py "$TMP"
rm -rf "$TMP"
```

> `init` 与 `verify` 的 `--mode` 必须一致（`full`/`lite`）；不一致会误报"缺失必备文件"。项目形态由台账 `docs/.doc-system.json` 的 `ui` 字段决定，`verify` 自动读取，无需再传参。

CI（`.github/workflows/verify.yml`）在推送 `main`、打 `repo-v*` tag、PR 时自动跑同一套检查（ubuntu + macOS 双跑）。
**红灯即打回**，不要靠 `--no-verify` 绕过；本地提交前先跑 `./scripts/verify.sh`。

## 5. 修改 skill 的标准动作

1. 确认改的是哪一层：方法论（references）／模板（assets）／脚本（scripts）／入口（SKILL.md）。
2. 改模板 → **同步更新引用它的 README 模板与 doc-templates 说明**（否则必然断链，历史上就踩过 prd 索引指向不存在文件）。
3. 跑 `./scripts/verify.sh` + 端到端临时目录验证。
4. 更新 `CHANGELOG.md`（新增 MINOR、修正 PATCH、破坏性 MAJOR）+ `VERSION` + frontmatter **`metadata.version`**（不要写顶层 `version`，也不要两处都写——双真源必漂移）。
5. 改完 skill 内容要跑 `./scripts/install.sh <name>` 更新本机副本，否则 agent 仍加载旧副本。
6. 若改了 `references/` 或 `SKILL.md` 正文，跑 `./scripts/portable.sh <name>` 确认单文件导出仍成文（标题层级、附录、未内联清单）；动到会被 Cursor 使用的 skill 时，再加跑 `--format cursor` 确认 `.mdc` frontmatter 可解析且无单条超 500 行。
7. **改动任何宿主的落点路径时，必须同步三处**：`install.sh` 的 `dest_root()`、`test-install.sh` 的落点断言、`docs/跨工具适配矩阵.md` 的对照表。三处不一致等于自造双真源——矩阵说一套、脚本做一套，而**装错目录是静默失效**（无报错、看起来一切正常）。加新宿主时同样三处一起改。
8. **新增/改动分发资产时（`marketplace.json`、`skills/*/README.md`、`skills/*/LICENSE`、`pack-skill.sh`），四处必须同步**：① `marketplace.json` 的条目要与 `skills/` 子目录**一一对应**（新增 skill 却忘了上架 = 用户装不到，而仓库里毫无异常）；② 每个 skill 必须有 `README.md`（市场卡片正文唯一来源）与 `LICENSE`（随包授权凭证，**仓库根有 LICENSE 不等于分发包里有**）；③ 新增 `install.sh` 支持的宿主不涉及这块，但新增 skill 一定要补这两件；④ 改完跑 `./scripts/pack-skill.sh all --dry-run` 确认 7 个都过体检。`verify.sh` §5/§5b 会盯住前两项，但**这是"能不能被别人装上"的事，错了是自己看不到的**。
9. 提交并打 `repo-vX.Y.Z` tag（人工确认后，用 `./scripts/release.sh repo-vX.Y.Z`，不要手写 `git tag -a`）。
   - **tag 落在承载变更的提交上**（见 §3.5）：`CHANGELOG` 条目与 `VERSION` 要和本次改动**同一个提交**，不要为发版单独补一个纯文档提交再打 tag。
   - 走 PR 时用 squash 合并，保证 `main` 上每个提交对应一条 `CHANGELOG` 条目。
10. **CHANGELOG 条目必须在打 tag 前写好**，它不只是给人看的记录：tag 消息、Release 正文都从它派生。标题写成 `## [repo-vX.Y.Z] - YYYY-MM-DD`（缺方括号或破折号会让派生逻辑静默取空），条目倒序，每节至少一条 `- `。校验：`python3 scripts/verify-changelog.py`。
   - 故意不打 tag 的条目（历史特例如 `v1.1.7/8/9`）必须在正文用引用行 `> 本条未单独打 tag…` 申明去向，否则校验报错——「忘了打」和「故意不打」不能都叫沉默。
   - 推 tag 后 `release-meta.yml` 会自动建 Release，**不必也不应手工建**；要改正文就改 CHANGELOG 再重跑 workflow，它幂等更新。
   - **但它读的是「tag 指向的提交」，不是 main 最新**。已发布的 tag 事后补改 CHANGELOG，重跑 workflow 不会生效（实测踩过）。同步正文得走手工：`gh release edit repo-vX.Y.Z --notes-file <(取自当前 CHANGELOG 的同章节)`。所以**条目要在打 tag 之前就写对**——发布后再改记录，本身也是失真。

> **本仓库自己的 tag 也要先占号。** 上面第 6 步的顺序是「先看 `repo-v*` 已被谁占了 → 定号 → 再提交」，而不是写完再挑一个没人用的号：并行会话下后者必然撞车。看当前占用：
>
> ```bash
> git tag -l 'repo-v*' | sort -V | tail -3     # 已落地
> git log --oneline -5                          # 在途
> ```
> 号一旦 push 就是别人的，不可复用；`repo-v1.1.11` 之后的号只能往上走。

## 6. 改动分级与变更同步清单（DoD）

本仓库的产物是 skill 包，不是部署到服务器的应用，所以治理规则按"改了会不会影响已发布副本"分级；完成定义以"改完能不能安全发版"为准。

**先判断要不要走发版流程**：

```
收到改动 → 是否触碰已发布内容（VERSION / SKILL.md frontmatter / CHANGELOG / 模板产物 / README 导航）？
  ├─ 否（本地草稿、纯讨论）→ 不升版、不发版
  └─ 是 → 按级别定验收范围 → 核对下表 → 人工确认 → release.sh 占号发版
```

**分级标准**：

| 级别 | 适用场景 | 验收范围 | 版本动作 |
|------|---------|---------|---------|
| **A** | 新增 skill / 删除或重命名目录 / 改 `SKILL.md` 的 `name` / 破坏性模板改造 | `verify.sh` + full/lite 双模各 init+verify + 涉界面/`--ui no` 各一遍 | MINOR 或 MAJOR |
| **B** | references 增补 / 模板或脚本功能增强 / 新增校验步骤 | `verify.sh` + 受影响模式的 init+verify | patch |
| **C** | 错字、措辞、链接修正，不改变行为 | `verify.sh` | 可不单独发版，随下次 patch 并入 |

**变更同步清单（改完逐条核对，不适用项要说明原因，不允许静默跳过）**：

| 产物 | A | B | C |
|------|---|---|---|
| `./scripts/verify.sh` 全绿 | ✅ | ✅ | ✅ |
| 临时目录 init+verify（`--mode` 配对） | ✅ 两模式 | ✅ 受影响模式 | ❌ |
| 涉界面 / `--ui no` 双形态实测 | ✅ | ⚠️ 涉及视觉表述时 | ❌ |
| full 产物与改动前逐字节对照 | ✅ | ⚠️ 改模板时 | ❌ |
| 三处版本同步（VERSION / `metadata.version` / CHANGELOG） | ✅ | ✅ | ⚠️ 若发版 |
| 根目录 `CHANGELOG.md` 新条目 | ✅ | ✅ | ✅ 可并入下一条 |
| `python3 scripts/verify-changelog.py` 通过 | ✅ | ✅ | ✅ |
| `./scripts/install.sh <name>` 更新本机副本 | ✅ | ✅ | ⚠️ 若改 skill 内容 |
| `./scripts/portable.sh <name>` 导出仍成文 | ✅ | ⚠️ 改 `SKILL.md`/references 时 | ❌ |
| `./scripts/portable.sh <name> --format cursor` 的 `.mdc` 合规且 ≤500 行/条 | ✅ | ⚠️ 改 `SKILL.md`/references 时 | ❌ |
| 文档导航补链接（新增文件时） | ✅ | ✅ | ✅ |
| 查看占用 → 人工确认 → `release.sh` 打 tag → `push-main.sh` 补推 main | ✅ | ✅ | ❌ |

> **前端字段的两条硬约束**（`verify.sh` 已固化为门禁，写错会红）：
> 1. `version` 只写 `metadata.version`。开放标准只认 `name` / `description` 两个必填项，`version` 属扩展字段，另写顶层可能被判非法；**两处都写 = 双真源**。
> 2. `name` 必须 kebab-case、≤64 字符；`description` ≤1024 字符。超限会被宿主静默截断，触发精度下降却不报错。

> tag↔版本对照的唯一真源是根目录 `CHANGELOG.md`（按 tag 倒序，每条标注 skill 版本变化），不再另建对照表，避免双真源漂移。

## 7. 文档导航

| 需要 | 看 |
|------|-----|
| 人怎么装、怎么用 | `docs/使用指南-人.md` |
| 英文摘要 / 对外介绍 | `README.en.md`（只覆盖定位、安装、宿主可用性；**改能力或宿主结论时两版同步**） |
| AI 怎么加载、怎么触发 | `docs/使用指南-AI.md` |
| 怎么新增 skill | `docs/新增-skill-规范.md` |
| 能不能装到某家 AI 上、路径在哪 | `docs/跨工具适配矩阵.md`（逐宿主路径 / 坑 / 验证状态 / 官方来源） |
| 想贡献 / 提 Issue | `CONTRIBUTING.md` + `.github/ISSUE_TEMPLATE/` + `.github/PULL_REQUEST_TEMPLATE.md` |
| 下一步做什么 / 候选 skill | `ROADMAP.md`（P0–P3 优先级，欢迎投票认领） |
| 报告漏洞 | `SECURITY.md`（走私有渠道，不开公开 Issue） |
| 单个 skill 的方法论 | `skills/eng-workflow/SKILL.md` |
| 工序流水线方法论 | `skills/eng-workflow/references/pipeline.md` |
| verify 红灯怎么查 | `skills/eng-workflow/references/troubleshooting.md` |
| 某个 `repo-v*` 对应哪个 skill 版本 | 根目录 `CHANGELOG.md`（按 tag 倒序，每条标注版本变化） |

## 8. 常见反例（改前对照）

| 反例 | 后果 | 正确做法 |
|------|------|----------|
| 只在 README 加链接，不建对应模板文件 | 生成后必然断链 | 加链接同时加 `.tpl`，或标注"待创建"不带链接 |
| 模板里写死 `gondola`/`barista` 等具体项目 | 复用到别的项目即错 | 用 `{{PROJECT_NAME}}` / `<!-- TODO -->` |
| 改完只看 diff 不实测 | 占位符未替换、路径错层 | 临时目录 init + verify |
| 只改 `VERSION` 不改 CHANGELOG | 版本不可追溯 | 三处版本同步 |
| 把业务内容抄进 references | 泄漏 + 失去通用性 | 抽象成机制，去掉业务名词 |
| 手写 `git tag -a … && git push` | 命令被重复执行时撞 `already exists`，整条 `&&` 链中断、tag 未推送 | 用 `./scripts/release.sh repo-vX.Y.Z`（幂等，可重跑收敛） |
| 打了 tag 却没写 CHANGELOG 条目 | tag 消息与 Release 正文取不到内容，静默变成空 | 先写条目再 `verify-changelog.py` 通过，最后 `release.sh` |
| 手工 `gh release create` | 正文与 CHANGELOG 双真源，改一处必漂移 | 推 tag 让 `release-meta.yml` 建；要改正文就改 CHANGELOG 重跑 |
| `echo "== X =="python3 - ...`（`echo` 后漏换行） | `python3` 成了 `echo` 的参数，heredoc 喂给忽略 stdin 的 echo，**整段检查一句没跑却返回 0** | 每段 `python3 <<PY` 独立成行；**新增门禁必须做一次「注入缺陷→必须变红」的反向验证**，否则区分不了"通过"与"没跑" |
| `$(grep -F x f \| head -1)` 出现在 `set -euo pipefail` 脚本里 | `grep` 无匹配 rc=1 → 被 `pipefail` 升级成脚本级终止，**后面的门禁全消失、日志突然变短**，极易被当成"跑完了没问题" | 预期可能为空的命令替换一律 `\|\| true`；`ls` 无匹配 rc=2 同理 |
| 回归测试用 `sed -n '/^# 4e\./,/^# 5\. 某段注释文字/p'` 抽取被测代码 | 一改注释措辞，结束锚点失配 → 一路抓到文件尾，把上千行无关代码混进来执行，断言集体错乱 | 锚结构（段标题编号 `/^# 5[a-z]*\./`），不锚文案 |
| 只 `bash -n` 校验打包脚本 | 抓不到"语法没问题但打包逻辑坏了"（如 zip 顶层变成散文件） | 真打一个包出来验结构和必需文件（`verify.sh` §5b 就是这么做的） |
| 在 `set -e` 下写 `[ cond ] && action` | 条件为假即返回非零，脚本在此中断 | 改 `if cond; then action; fi` |
