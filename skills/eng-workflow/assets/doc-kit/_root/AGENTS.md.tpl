# AGENTS.md — {{PROJECT_NAME}} AI 编程助手指南

> 供 AI 编程助手读取。**每次会话开工前只读两份**：本文件 + `docs/context.md`。
> 其余文档（`WORKFLOW.md`、`versions/`、`design/` 等）**按阶段查**，不要开工时全读——把上下文留给任务本身。
> 不确定该读哪份时，查 §6 文档导航。

## 0. 部署与变更管控（最高优先级，人机同规）

> ⚠️ 本节是所有线上行为的第一约束，优先级高于任何自动化默认逻辑与历史习惯。完整规则见 `DEPLOYMENT.md`。

### 总原则：本地开发自由，线上变更一律人工确认

- **必须人工当次确认**：部署构建、上传服务器、服务 stop/start、发布/回滚脚本、ssh 登录（含只读）、服务器配置、服务器 DB 写入/数据同步。
- **无需确认**：本地运行与测试、本地 DB、本地代码改动、`git commit/tag/push`。
- 一次确认只对一次「环境 + 版本」有效；改环境/版本/范围都必须重新确认。

### 边界清单

| 动作 | 默认行为 | 何时允许 |
|------|---------|---------|
| 生产/测试部署构建 | ❌ 禁止 | 人工确认本次发布后 |
| rsync/scp 上传服务器 | ❌ 禁止 | 人工确认本次发布后 |
| 服务 stop/start（禁止热替换） | ❌ 禁止 | 发布窗口内且人工确认 |
| 发布/回滚脚本 | ❌ 禁止 | 人工确认 + 脚本闸门输入 |
| ssh 登录服务器（含只读） | ❌ 禁止 | 人工确认后，仅只读命令 |
| 服务器配置 / crontab / 证书 | ❌ 禁止 | 人工确认，改前备份、改后验证 |
| 服务器 DB 写入 / 数据同步 | ❌ 禁止 | 人工确认（高危需双人复核 + 快照） |
| 本地代码改动 + 本地验证 | ✅ 自由执行 | — |
| 本地 DB 读写 | ✅ 自由执行 | 仅限本地，不得与服务器同步 |
| git commit / tag / push | ✅ 正常执行 | — |

### AI 行为协议（强制执行）

1. **不主动部署**：出现"部署/上线/发布/同步/上传"时，只输出变更单（环境、版本/commit、变更内容、影响面、回滚点、停服时长、验证方式），然后停在等待人工确认。
2. **确认话术**：必须收到形如 `确认部署 prod vX.Y.Z` / `确认回滚 prod` 的精确指令；"看着办""上次那样"不算确认。
3. **不得绕过闸门**：禁止用环境变量确认、`yes |`、后台任务、内联 rsync 跳过脚本确认。
4. **不碰真实凭证**：不读取、不打印、不上传私钥、`.env.production` 等。
5. **误操作即上报**：立即停止、保留现场、按手册回滚并告知人工，不得隐瞒。

### 判断流程

```
收到任务 → 是否涉及线上/服务器（构建、上传、停服、改配置、同步数据、ssh）？
  ├─ 否 → 纯本地流程，按默认开发动作执行
  └─ 是 → 先出变更单并等待精确确认话术 → 确认后按 cicd/02 执行 → 留痕发布单
```

## 1. 项目概述

<!-- TODO: 一段话说明项目是什么、技术栈、生产环境地址 -->

## 2. 仓库结构

<!-- TODO: 目录树与关键模块职责 -->

## 3. 关键约定

<!-- TODO: 前后端契约、数据来源、第三方 Mock 策略、平台约束 -->

## 4. 开发命令

<!-- TODO: 统一入口、单端启动、测试命令 -->

## 5. 编码规范

<!-- TODO: 后端 / 前端 / 样式的关键约定 -->

## 6. 文档导航

> 下表是**路由表**，不是阅读清单。开工只读本文件 + `context.md`，其余按「何时读」列到点再读。

| 文档 | 何时读 |
|------|--------|
| `DEPLOYMENT.md` | ⚠️ 任何涉及线上/服务器的动作前**必读** |
| `docs/blockers.md` | ⚠️ 涉及发布/第三方/通知/i18n 前必读 |
| **`docs/versions/registry.md`** | ⚠️ **动手写代码前必读**——★ **唯一仲裁点**：先在这里拿号，拿不到不许动手 |
| `docs/design/` | ⚠️ 涉及数据/接口/架构变更前必读 |
| `docs/context.md` | **每次会话开工必读**（已含在开头两份里） |
| `docs/versions/README.md` | 要发版、或不清楚版本信息该写哪时 |
| `docs/WORKFLOW.md` | 走完整流水线、或要查某阶段放行条件时 |
| `docs/adoption/00-接入盘点.md` | 存量项目接入阶段（接完即冻结） |
| `docs/prd/` | 澄清需求、写验收标准时 |
| `docs/architecture/` | 改动触及模块边界时 |
| `docs/testing/` | 写用例、执行测试时 |
| `docs/cicd/` | 改流水线、发布或回滚时 |
{{#full}}| `docs/config/` | 涉及环境变量/开关时 |{{/full}}
{{#full}}| `docs/help/` | 用户可见功能变更时 |{{/full}}
| `docs/changelog.md` | A/B 级改动归档时 |

## 7. 有意偏离设计文档

<!-- TODO: 表格：偏离项 / 原设计 / 实际实现 / 原因 -->

| 偏离项 | 原设计 | 实际实现 | 原因 |
|--------|--------|----------|------|
| — | — | — | — |

## 8. AI 助手工作流（强制，不是建议）

> **这一节的每一条都是硬约束。** 违反其中任何一条，改动都不允许进主线。本节由 `.git/hooks/pre-commit` 与 `pre-push` 机器校验（见 §8.3）：直接提交 main、未经占号的 tag、跳过验证的推送，都会被 hook 拒绝，不依赖你自觉。

1. **读上下文**：只读 AGENTS.md + `docs/context.md`。版本分工、工序、设计文档都按阶段查，不开工时全读。
2. **查设计**：涉及数据/接口变更**必须**先读对应 design 文档。
3. **先占版本号**（每次改动都要）：`./scripts/version-claim.sh claim vX.Y.Z --topic "主题"`，登记进 `docs/versions/registry.md` 并推到远端。**没占到号不许开工**——详见 §8.2。
4. **必须开独立分支 + 独立 worktree**：`./scripts/version-claim.sh worktree vX.Y.Z` 建 `../<项目>-vX.Y.Z` 与分支 `ver/vX.Y.Z`，**在里面改**。
5. **改代码**：遵循第 5 节规范。
6. **必须验证**：按 §8.1 改动级别选测试范围，非全量不跑全量测试。**验证没过不许合并。**

   > 「验证通过」的判据：该级别要求的测试命令实际跑过，**退出码为 0**，且输出里没有被略过的用例。贴给用户看的是命令与真实输出，不是「应该没问题」。

7. **更新文档**：按 §8.1 变更同步清单逐项核对。不适用项**必须**在回复中说明原因，不允许静默跳过。
8. **落地并打 tag**：**`./scripts/commit.sh -m "…（vX.Y.Z）"` → `./scripts/version-claim.sh land vX.Y.Z` → tag → push**。tag 号必须是第 3 步占到的那个。
   - **land 必须在 commit 之后、tag 之前**：land 会把当前 HEAD 记进注册表的「tag 提交」列。顺序反了（先 land 再 commit），记下的就是改动**之前**的提交，事后反查"这次发版对应哪段代码"会指错。
   - 已经打了 tag 才发现顺序反了：`land vX.Y.Z --at vX.Y.Z` 把登记改到 tag 实际指向的提交；脚本会提示两者不一致。
9. **只有全部通过后才合并回主线**：合并用 squash（`git merge --squash`），一个意图一个提交，同步写 CHANGELOG 与版本号。合并后主线上的每个提交，都应能一对一追溯到 `docs/versions/registry.md` 的一行。

### 8.0 三条禁止（最容易犯，也最难事后发现）

1. **禁止直接提交 main。** 任何改动（哪怕改一个错别字）都走分支。理由：直接提交 main 会让 tag、CHANGELOG、版本号三者与提交对不上，而事后**无法从历史里分辨哪些提交是"绕过去的"**。
2. **禁止未占号就改动并打 tag。** 撞号会被别人抢走，改号时 `implemented/`、`changelog.md`、时间线、tag 四处都要改，代价远大于先花 30 秒占号。
3. **禁止把"改动很小"当作跳步的理由。** 「改个超时时间」「加个环境变量」「更新 README」全部按流程走。过去真正的历史错乱，几乎都不是大改造成的。

### 8.1 变更同步清单（DoD——代码完成 ≠ 任务完成）

| 级别 | 适用场景 | 测试范围 | 文档更新 | tag |
|------|---------|---------|---------|-----|
| A（全量） | 新功能/新接口/表结构/跨层 | 全量 + 冒烟 | changelog + context + 设计 + 帮助 + 知识库 | ✅ patch 递增 |
| B（标准） | 小功能/UI 优化/单端 | 改动端 + 类型检查 | changelog + context | ✅ patch 递增 |
| C（轻量） | 样式/文案/label/小 bug | HMR 验证 | 仅 context（约定变更时）+ 时间线一行 | ✅ patch 递增 |

不适用项须在回复中说明原因，不允许静默跳过。

### 8.2 tag 命名规则与版本号抢占

- 含代码改动走 `vX.Y.Z`（patch 递增，每次独立改动必打）；纯文档/治理走 `docs-vX.Y.Z`，独立号段；用过号**永久不复用**。
- **两个号段各自独立计数**：`v1.2.3` 与 `docs-v1.2.3` 可以同时存在，互不占位。注册表的「版本」列**只写裸号 `vX.Y.Z`**，`docs-` 前缀由「号段」列表达——写进版本列会拼成 `docs-docs-v1.2.3`，脚本与 `verify` 都会拒绝。
- 大功能 `vX.Y.0` 仅在实际功能新增/架构变更时递增。
- **版本号必须先占后用**，`docs/versions/registry.md` 是唯一仲裁点：

```bash
./scripts/version-claim.sh next                               # 只看下一个可用的功能号
./scripts/version-claim.sh next --docs                        # 只看下一个可用的文档号（另一池）
./scripts/version-claim.sh claim vX.Y.Z --topic "主题"         # 占号（推到远端才算占到）
./scripts/version-claim.sh claim vX.Y.Z --docs --topic "主题"  # 占文档号（tag 为 docs-vX.Y.Z）
./scripts/version-claim.sh claim vX.Y.Z --if-free --topic "…"  # 被占就自动顺延
./scripts/version-claim.sh land vX.Y.Z                        # 落地（记当前 HEAD；必须排在 commit 之后）
./scripts/version-claim.sh land docs-vX.Y.Z                   # 文档号落地（唯一键就是 tag 名）
./scripts/version-claim.sh land vX.Y.Z --at vX.Y.Z            # 已先打了 tag：把登记改到 tag 指向的提交
./scripts/version-claim.sh release vX.Y.Z                     # 弃号（号仍永久作废）
./scripts/version-claim.sh release docs-vX.Y.Z                # 弃文档号
./scripts/version-claim.sh check                              # 注册表 vs 真实 tag 体检（两个号段都查）
./scripts/version-claim.sh worktree vX.Y.Z                    # 建 ../<项目>-vX.Y.Z，分支 ver/vX.Y.Z
```

**三条硬规则（并行时缺一条就出事）**：

1. **先占号再动工。** 占号是 CAS（基于远端主分支的 non-fast-forward 校验），撞了会被明确拒绝而不是悄悄覆盖。各会话独立判号，撞了要到提交阶段才发现，代价最大。
2. **占号必须推到远端。** 只改本地 `registry.md` 别人看不见，等于没占。
3. **不要 `git add -A` / `git add .`。** 共用工作区会把别人改到一半的文件卷进你的 commit，**diff 里还看不出来**，review 才会发现。按路径显式添加；提交前先 `git status --short` 逐条确认"这是我改的吗"，不确定的一律不加；提交信息里写清版本号，便于和 `registry.md` 那行对上。

**worktree 的局限**：它隔离工作区与索引，但**不隔离 `refs`**——实测一个 worktree 建的 tag，另一个立刻可见并报 `already exists`。所以 worktree 解决"改文件互相踩"，**解决不了"抢同一个版本号"**，占号这一步不能省。

**号不撞 ≠ 能并行跑通**：**端口**（每会话固定端口段 3100/3200 写进各自 `.env`）、**测试数据库**（独立 schema 或独立临时库文件，绝不共用）、依赖与生成物（下载缓存可共享，安装结果各自保留）这三样 worktree 也不解决——它只检出被跟踪文件，`.env`、本地库、`node_modules` 通常被 gitignore 排除，**新目录里根本不存在**。建完 worktree 第一件事是按 `.env.example` 补环境，否则测试必因缺变量失败，且最容易被误判成代码问题。

**CI 侧是并列防守，不是替代**：`concurrency` 组管"同一组同时只跑一个 run"（发版用 `cancel-in-progress: false` 排队，CI 检查才用 `true`）；占号脚本管"撞了也不出错"。只配 `concurrency` 不够——它管不到本地手工发版，也管不到别的 CI 平台。

> **没占到号就写完才发现**：补 `claim` 仍有效，只是失去提前发现撞号的好处；若号已被别人占走，**改号必须把 `implemented/`、`changelog.md`、时间线里的号一起改**，不要只改 tag。
>
> 展开版（为什么不用本地锁文件、多会话推荐姿势、TTL 与弃号、CI 细节）见 [`docs/versions/registry.md`](docs/versions/registry.md)——这里只留规则与命令，细节不重复。与本文冲突时以本文为准。

### 8.3 流程门禁（hook 装了会自己拦）

`init` 会把两个 hook 装进 `.git/hooks/`（也可手动 `./scripts/install-hooks.sh`）：

| hook | 拦截什么 | 只在该场景放行的逃生口 |
|------|---------|---------------------|
| `pre-commit` | 在 `main`/`master` 上提交；提交信息里没有 `vX.Y.Z` | `ALLOW_MAIN_COMMIT=1 ./scripts/commit.sh -m "..."`（仅限**初始化仓库**、**回滚**、**纯 CI 修复**）；`ALLOW_NO_VERSION=1 ...`（确无版本号的杂项）——两种都必须在提交信息里写明原因 |
| `pre-push` | 推送了未在 `docs/versions/registry.md` 登记的新 tag | `ALLOW_PUSH_DIRECT=1 git push ...`（应急，事后必须补登记 `version-claim.sh land <tag>`） |

**为什么提交要用 `./scripts/commit.sh` 而不是 `git commit`**：pre-commit 执行时 git **还没**把本次消息写进 `COMMIT_EDITMSG`，而部分环境（实测包括某些沙箱化终端）连消息参数都不传给 hook。于是「提交信息必须带版本号」这条用 `git commit` 时拿不到消息，只能退化成提示——**或者更糟：读到上一次的旧消息而恒真，测试还全绿**。`commit.sh` 把消息写进暂存区的 `.doc-commit-msg`，hook 从索引读，这是唯一在所有环境都成立的信道。它同时拒绝 `--no-verify`。

**hook 是本地防线，不是唯一防线**：它挡不住 `--no-verify`、挡不住别的机器、挡不住 CI 平台的网页直接编辑。所以 §8.1 的 DoD 仍是主判据，hook 只是让"忘了"这件事有个成本。CI 侧另有 `verify.yml` 跑同一套检查。
