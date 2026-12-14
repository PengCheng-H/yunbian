# 芸编 yunbian

[![verify](https://github.com/PengCheng-H/yunbian/actions/workflows/verify.yml/badge.svg)](https://github.com/PengCheng-H/yunbian/actions/workflows/verify.yml)
[![tag](https://img.shields.io/github/v/tag/PengCheng-H/yunbian?label=repo)](https://github.com/PengCheng-H/yunbian/tags)
[![python](https://img.shields.io/badge/python-3.12-3776AB?logo=python&logoColor=white)](https://www.python.org/)

> 古人以芸香草置书中辟蠹，故称书卷为「芸编」。
> 此库收卷：可复用的技艺、法度与工具。

**中文（本页，完整版）** · [English summary](./README.en.md) — 英文摘要只覆盖「是什么 / 装到哪 / 哪些宿主真的可用」，细节以本页为准。

存放与维护可复用 AI Skill 的仓库。每个 skill 是一份**可被 AI 编程助手按需加载的能力包**：一套方法论 + 可复制模板 + 可执行脚本。

### 它解决什么问题

**给「人和 AI 一起改代码」补上一张共同的工序表和几道必须签字的门。** 不提升 AI 的编码能力，管的是另一层：谁说了算、按什么顺序干、干完怎么留证据、出了问题查得到谁。

| 没有它 | 有它 |
|---|---|
| 规矩只在你脑子里，AI 下一轮就违反了 | 一张工序表，人机共用同一套规矩 |
| 「已确认」是口头承诺，审了什么查不到 | 四道门（G1/G3/G5/G7）留署名与日期 |
| 同一事实三处各写一版，改一处忘两处 | 每类信息唯一落点，最多 16 类 |
| 两个 AI 会话同时发版，版本号撞车 | 开工先占号，不是打 tag 才冲突 |
| 截图看着没溢出，真机上有滚动条 | 强制视口截图，图上数字和真实渲染一致 |

**分工**：人负责「要不要做、能不能发」，Agent 负责「怎么做、做完自检」。

| 给人 | 给 Agent |
|---|---|
| 四道签字门 / 工序表 / 唯一落点 / 变更单与回滚记录 / 跨版本审查报告 | `AGENTS.md` 边界规则 / 阶段技能注册表 / 可执行判据 / 可测验收标准 / 版本号抢占脚本 |

> **完整版**（全景工序图、每个阶段调哪个 skill 怎么触发、**明确的边界——做不到什么**、定制与提 issue）见 **[docs/它到底解决什么问题.md](./docs/它到底解决什么问题.md)**。最小可用组合：研发流程管理师 + 发版管理师，覆盖上面五条中的四条。

> **想直接看生成效果？** 有两个填满的示例，看哪个取决于你的项目形态：
>
> | 示例 | 形态 | 适合看什么 |
> |------|------|-----------|
> | [yunbian-demo](https://github.com/PengCheng-H/yunbian-demo) | 纯后端（`ui=false`）「芸编示例项目」 | **一份填好的文档该写多深**——待填标记从 185 处降到 2 处，每处都有归属 |
> | [yunbian-web-demo](https://github.com/PengCheng-H/yunbian-web-demo) | 涉界面（`ui=true`）「订货台」Web 项目 | **发布运维篇** + 视觉与资源目录：5 个真实版本、发布回滚记录、S10-R 审查报告、视觉方案 |
>
> 两个都是 `eng-workflow` 真实生成、按真实项目填满的，不是展示页也不是空骨架。

当前收录 **7 个 skill**。名字就是你在市场上的卡片标题：

| Skill | 版本 | 它管什么 | 什么情况下该装 |
|-------|------|---------|--------------|
| **研发流程管理师**<br>[`eng-workflow`](./skills/eng-workflow/) | 2.0.2 | 改代码要过哪几步、谁能签字、卡在哪。一张工序表管全程，附带文档体系、阶段技能路由、多会话不抢版本号、视觉规范、存量项目接入 | 任何有代码、要长期维护的项目 |
| **发版管理师**<br>[`release-ops`](./skills/release-ops/) | 1.1.2 | 发版这件事本身：打 tag、推分支、多会话抢号、回滚决策、灰度放量、变更单 | 要发版，或几个 AI 会话同时干活怕抢号 |
| **代码审查官**<br>[`code-review`](./skills/code-review/) | 1.1.2 | 按清单分层审代码，审完留证据。含「两侧单跑全绿、合并后必红」这类语义冲突 | 走 PR 审查、审查标准不一致的团队 |
| **多任务管理师**<br>[`parallel-work`](./skills/parallel-work/) | 1.1.2 | 几个任务同时开工，各占一份代码和端口，谁也不踩谁，会话断了能接上 | 同一仓库多任务并行、多个 AI 会话各改各的 |
| **部署管理师**<br>[`env-promotion`](./skills/env-promotion/) | 1.0.3 | 代码从测试到线上：谁往哪条分支合、谁签字、出事怎么回滚、热修要不要回灌 | 有多套环境、说不清哪条分支上生产 |
| **文档管理师**<br>[`doc-audit`](./skills/doc-audit/) | 1.0.2 | 翻文档找病：断链、写着 v1.72 其实已经 v1.73 的过期版本号、重复占用的编号。只记台账不动手 | 接手存量项目、文档和代码已经对不上 |
| **界面检查师**<br>[`ui-baseline`](./skills/ui-baseline/) | 1.0.2 | 统一视口截图存档，保证图上的数字和实际对得上，改版好对比「有没有变形」。只出证据，不修界面 | 要做界面审查、视觉回归，或被「截图看着溢出」坑过 |

> **七个 skill 怎么分工**：一个管流程，五个管具体活动，一个管取证。
>
> - **研发流程管理师**回答「这一步该谁做、在哪个阶段、过没过门禁」——它是总调度，不干具体活。
> - **发版管理师**管「把代码送出去」；**部署管理师**管「代码沿哪条路走到线上、要不要回灌」；**多任务管理师**管「几个任务怎么互不干扰」。涉及发版时先按发版管理师占号，再开工作副本。顺序是 **开空间 → 往上走 → 占号发版**，颠倒了「生产是什么」就没有唯一答案。
> - **代码审查官**审单个改动，**文档管理师**审文档有没有跟代码脱钩，**研发流程管理师**的跨版本审查查长期累积的问题——三者的区别是「一次」、「一摊」、「一路」。
> - **界面检查师**和**文档管理师**是取证手段，需要时接进来，不占工序位置。
>
> 具体到哪一步该调哪个 skill、没装时怎么装，写在生成出来的 `docs/WORKFLOW.md` 第六节（阶段技能注册表）里。方法论不复制进模板——避免同一件事两处写、改一处忘一处。

---

## 三分钟上手

### 1. 安装 skill

skill 本体遵循 [Agent Skills 开放标准](https://agentskills.io)，装到各家 AI 助手只需换目录：

```bash
# 默认装到 WorkBuddy（向后兼容，不写 --host 就是它）
./scripts/install.sh eng-workflow

# 装到其他助手（用户级）
./scripts/install.sh eng-workflow --host claude     # Claude Code  ~/.claude/skills
./scripts/install.sh eng-workflow --host codex      # Codex CLI    ~/.agents/skills
./scripts/install.sh eng-workflow --host cursor     # Cursor       ~/.cursor/skills
./scripts/install.sh eng-workflow --host gemini     # Gemini CLI   ~/.gemini/skills
./scripts/install.sh eng-workflow --host copilot    # Copilot      ~/.copilot/skills
./scripts/install.sh eng-workflow --host windsurf   # Windsurf     ~/.codeium/windsurf/skills
./scripts/install.sh eng-workflow --host trae       # Trae         自动探测 ~/.trae-cn 或 ~/.trae

# 只装一份，同时服务 Codex / Cursor / Gemini CLI / Copilot
./scripts/install.sh eng-workflow --host agents     # 通用共享路径 ~/.agents/skills

# 一次装到全部宿主
./scripts/install.sh all --host all                    # 用户级
./scripts/install.sh all --host all --project /path     # 项目级

# 多宿主日常同步（git pull 后一条命令刷完，并核对各副本版本）
./scripts/sync-local.sh                                # 默认 workbuddy + trae
./scripts/sync-local.sh --hosts workbuddy,trae,claude   # 指定宿主组合

# 只装到某个项目（随项目走，团队 clone 即得）
./scripts/install.sh eng-workflow --project /path/to/your-project

./scripts/install.sh --list-hosts                       # 查看全部落点
```

> **`.agents/skills` 是通用路径。** Codex、Cursor、Gemini CLI、GitHub Copilot 的官方文档都明确读它，所以 `--host agents` 装一份即可服务四家。它**不在 `--host all` 里**——`all` 已通过 `codex` 覆盖同一目录，再列一次会重复装同一路径两遍。**逐家路径、各自的坑与验证状态见 [docs/跨工具适配矩阵.md](./docs/跨工具适配矩阵.md)**。

### 1b. 从市场装（不 clone 仓库）

不愿意 clone 也行，三个渠道任选——**装的是同一份文件，只是分发方式不同**：

| 方式 | 命令 / 操作 | 说明 |
|---|---|---|
| **一条命令装**（推荐） | `curl -fsSL https://raw.githubusercontent.com/PengCheng-H/yunbian/main/scripts/install-remote.sh \| bash` | 自动取快照 + 装进宿主 + 复核。加 `-s -- --host claude` 换宿主，`-s -- --skill release-ops` 只装一个 |
| **skills.sh** | `npx skills add PengCheng-H/yunbian` | 按 skill 逐个选择安装。**这句命令本身就是收录来源**——skills.sh 是遥测驱动，有人装才会被索引 |
| **Claude 插件市场** | `/plugin marketplace add PengCheng-H/yunbian`<br>然后 `/plugin install code-review@yunbian` | 按 `.claude-plugin/marketplace.json` 分发，卡片显示中文展示名 |
| **单包离线** | 从 [Releases](https://github.com/PengCheng-H/yunbian/releases) 或 `./scripts/pack-skill.sh all` 取 zip，解压进对应宿主的 skills 目录 | 给按「一个 skill 一张卡片」审的市场（腾讯 SkillHub 等）和企业内网分发 |

一条命令装的常用变体：

```bash
# 换宿主（默认 workbuddy）
curl -fsSL .../install-remote.sh | bash -s -- --host claude
# 只装一个 skill
curl -fsSL .../install-remote.sh | bash -s -- --skill release-ops --host claude
# 装到某个项目（随项目走）
curl -fsSL .../install-remote.sh | bash -s -- --host claude --project ~/work/myproj
# 锁版本（企业内网建议）
curl -fsSL .../install-remote.sh | bash -s -- --ref repo-v1.1.54
# 只看看会做什么，不写文件
curl -fsSL .../install-remote.sh | bash -s -- --dry-run
```

> 依赖只有 `curl` 和 `python3`（macOS 与主流 Linux 都自带）。**解压刻意不用 `unzip`**——实测 Info-ZIP 6.00 解 GitHub archive 时会把带 UTF-8 标志位的中文文件名解坏，且会交互式追问，`curl | bash` 场景下直接失败。
>
> 单包 zip 的结构是 `code-review/SKILL.md`（带一层同名目录），**解压后不能多套一层**——`code-review/code-review/SKILL.md` 宿主会找不到。所以解压到宿主 skills 目录时用 `unzip xx.zip -d ~/.claude/skills/`，别先建目录再解压进去。

安装后位置（用户级）：
- WorkBuddy：`~/.workbuddy/skills/eng-workflow/`
- Claude Code：`~/.claude/skills/eng-workflow/`（其余宿主同理，见 `--list-hosts`）

安装会在副本里写一份 `.install.json`（来源仓库 / commit / 版本 / 宿主 / 时间）。**副本是静态的**，装完即与仓库脱钩，不会自动更新，所以随时可以自检：

```bash
bash ~/.claude/skills/eng-workflow/scripts/skill_selfcheck.sh
```

落后时会打印版本对比、变更级别（PATCH/MINOR/MAJOR）和更新命令，退出码 10；已是最新、24 小时内已确认无更新、或查不到上游时退出 0。skill 自身也会在会话首次使用时跑一次 `--quiet`。

**它只提示，不会自动更新。** 副本不在 git 管理下，`rsync --delete` 覆盖后本地定制无法恢复；且会话中途换规则会让前后产物自相矛盾。更新始终由人执行。

#### 不支持目录结构的宿主：导出单文件

Windsurf 的 `.windsurfrules`、GitHub Copilot 的 `copilot-instructions.md` 这类通道**每次提示都整份常驻**，不认 skill 目录。用导出器摊平成单文件：

```bash
./scripts/portable.sh code-review                      # → portable-out/code-review.md
./scripts/portable.sh code-review --format rules        # → *.rules.md（纯规则，无附录分隔）
./scripts/portable.sh all --out ./out                   # 全部导出
./scripts/portable.sh eng-workflow --max-chars 40000  # 超限则 rc=1 并解释后果
```

**如实说明边界**：单文件只能承载方法论（`SKILL.md` + `references/`）。`assets/` 模板与 `scripts/` 脚本**无法内联**——模板内联会丢占位符语义，脚本内联成死代码。导出文件末尾的「附录 B」会列出它们；需要时请回到目录形态。

体积是这个方案的硬约束：`code-review` 摊平约 5,100 token，`release-ops` 约 5,200，`parallel-work` 约 5,300，`env-promotion` 约 **8,100**（三份方法论 + 拓扑取舍，比其余执行型 skill 重），而 `eng-workflow` 约 **45,100**——后者不适合常驻式宿主，应装到支持按需加载的宿主（Claude Code / Codex / Gemini / 本仓库默认的 WorkBuddy）。常驻式与按需加载不可兼得，这是取舍不是 bug。

#### Cursor：两套机制并存，别选错

Cursor 有**两条**独立通道，用途不同，不是替代关系：

| 通道 | 位置 | 加载方式 | 适合 |
|---|---|---|---|
| **skills**（推荐） | `.cursor/skills/`、`.agents/skills/` | 按需加载（Agent 判断或 `/技能名` 显式调用） | 多步流程、带 `references/` 的方法论 |
| **rules** | `.cursor/rules/*.mdc` | 常驻注入，按 frontmatter 决定触发 | 短约束、风格规则 |

**本仓库的 skill 装 `--host cursor` 就是走 skills 通道**，Cursor 自 2.4 起原生读 `SKILL.md`，无需任何转换。`--format cursor` 是给"想把它当 rules 常驻"的场景准备的补充选项。

导出 `.mdc` 规则目录时：往 `.cursor/rules/` 放普通 `.md` 会**被静默忽略**（没有 frontmatter 承载 `description`/`globs`/`alwaysApply`，无任何报错）——这是最常见的失效原因。

```bash
./scripts/portable.sh all --format cursor                        # → portable-out/cursor/
./scripts/portable.sh code-review --format cursor --globs "docs/**/*.md,AGENTS.md"
```

导出结果**按主题拆分**：主体规则一条，每条 `references/` 各一条。这不是为了好看——Cursor 官方建议单条规则 ≤500 行，`eng-workflow` 若整体导出会到 500+ 行，正好踩上限。拆分后最大一条 341 行。

#### 发布到市场：整个仓库 vs 单个 skill

这两个问题常被混为一谈，实际是**两套不同的分发机制**，各自解决不同的事：

| 渠道 | 形态 | 适合 | 本仓库做法 |
|---|---|---|---|
| **Claude 插件市场** | 仓库即市场，用户 `/plugin install` | 一次装全套、跟随更新 | `.claude-plugin/marketplace.json` 把 7 个 skill 各列一条 |
| **单 skill zip** | 一个信封 | 上传到需要 zip 的平台（SkillHub、企业内部仓库） | `./scripts/pack-skill.sh <name>` |

**Claude 插件市场走"整个仓库发布"**——不是把 7 个 skill 各发一次，而是仓库根放一份 `marketplace.json` 声明 7 个条目，用户加一次市场源、按需装其中任意几个：

```bash
claude plugin marketplace add PengCheng-H/yunbian
claude plugin install code-review@yunbian
```

```bash
# 单 skill 打 zip（体检 + 交叉校验版本号）
./scripts/pack-skill.sh code-review                  # → pack-out/code-review.zip
./scripts/pack-skill.sh all --out ./dist             # 全部
./scripts/pack-skill.sh eng-workflow --dry-run     # 只体检不打包
```

zip 顶层是 `<skill>/`（不是散文件——散文件会让平台解压出一堆垃圾），内含 `SKILL.md` + `README.md` + `LICENSE` + `VERSION`。**体检三件套缺一不可**：`README.md` 是市场卡片正文的唯一来源，缺了用户点进去一片空白；`LICENSE` 是随包上传的授权凭证，缺了审核打回或产生授权歧义（**仓库根有 LICENSE 不等于分发包里有**，zip 只打 skill 目录）。

两把脚本分工：`portable.sh` 是**换形态**让宿主读得懂，`pack-skill.sh` 是**换个信封**让市场收得下。前者不改内容语义，后者不改文件结构。

| 触发方式 | frontmatter 组合 | 本脚本默认 |
|---|---|---|
| Apply Intelligently（Agent 判断） | 有 `description`、无 `globs`、`alwaysApply: false` | ✅ 默认 |
| Apply to Specific Files（按文件） | 有 `globs`、`alwaysApply: false` | 加 `--globs` |
| Always Apply（每次注入） | `alwaysApply: true` | 不提供——每条常驻规则都在消耗上下文 |

导出目录里附一份 `README.md` 说明怎么装、怎么验证、哪些资源没内联。装法：

```bash
cp portable-out/cursor/*.mdc <项目>/.cursor/rules/
```

### 2. 在项目里生成文档骨架

```bash
python3 ~/.workbuddy/skills/eng-workflow/scripts/init_doc_system.py /path/to/your-project --name 你的项目名
```

默认（`--mode full`、涉界面）生成 **73 个文件**：根目录 `AGENTS.md` / `DEPLOYMENT.md` / `CLAUDE.md` + `docs/` 全套（含 `WORKFLOW.md` 工序地图）+ `scripts/version-claim.sh` / `commit.sh` / `githook-gate.sh` / `install-hooks.sh`（后三个是流程门禁），全部带 `<!-- TODO -->` 提示（完整模式下 114 处）。

四种裁剪组合的实际产物数量，方便你对账：

| 模式 | 涉界面 | 文件数 | 说明 |
|---|---|---|---|
| `full`（默认） | 是 | **73** | 全套，含视觉方案与整套资源目录 |
| `full` | 否（`--ui no`） | 59 | 纯后端 / CLI / SDK：去掉视觉方案与 `docs/assets/`、`docs/versions/assets/` |
| `lite` | 是 | 52 | 小工具：再跳过 ADR / 审计 / 帮助手册 / 配置 / 发布记录 |
| `lite` | 否 | 42 | 最小集：既是小工具又不涉界面 |

> 这些数字由 `scripts/verify.sh` 端到端持跑守着，改了模板却不更文档会被门禁揪出来。

两个可选开关，按项目形态和规模裁剪生成范围：

| 开关 | 作用 |
|------|------|
| `--ui no` | 项目不涉界面（纯后端 / CLI / SDK / 定时任务）：不生成 `docs/design/05-视觉方案.md`、`docs/assets/` 整套资源目录、`docs/versions/assets/`，验收也不再提醒视觉规范。不填按"涉界面"处理 |
| `--mode lite` | 小工具：跳过 ADR / 审计 / 帮助手册 / 配置 / 发布记录 |

`--ui` 会写进台账 `docs/.doc-system.json`，事后改主意重跑一次即可补齐或裁剪。

> **生成的 `scripts/version-claim.sh` 带执行位**，可以直接 `./scripts/version-claim.sh`。若你的项目是 1.14.0 及更早版本生成的，那个脚本当时是 0644（跑起来 `permission denied`）——**重跑一次 `init_doc_system.py` 会自动补上执行位，脚本内容一字不动**，终端会打印「顺手修好 N 个脚本的执行位」。不用手动 `chmod`，也不用担心覆盖你已填的文档。

### 2a. 生成即装好流程门禁（1.15.0 起）

`AGENTS.md` 里写「强制」不等于强制——**文档没有执行力**。1.15.0 起 `init_doc_system.py` 会把两个 git hook 装进 `.git/hooks/`（目标不是 git 仓库则跳过并提示补装命令）：

| hook | 拦什么 | 逃生口（必须写明原因） |
|------|--------|---------------------|
| `pre-commit` | 在 `main`/`master` 上提交；提交信息里没有 `vX.Y.Z` | `ALLOW_MAIN_COMMIT=1`（初始化/回滚/纯 CI 修复）、`ALLOW_NO_VERSION=1` |
| `pre-push` | 推送未在 `docs/versions/registry.md` 登记的新 tag | `ALLOW_PUSH_DIRECT=1` |

配套 `scripts/commit.sh` 是提交入口：`./scripts/commit.sh -m "feat(x): 改了什么（v1.2.3）"`。**别用 `git commit -m`**——pre-commit 执行时 git 还没把消息写进 `COMMIT_EDITMSG`，部分环境甚至连消息参数都不传给 hook，于是版本号检查读不到消息：轻则退化成提示，重则读到上一次的旧消息而恒真（看着在管，其实没管）。

`./scripts/install-hooks.sh --check` 看装没装，`--remove` 卸载；已有他人写的 hook 会先备份成 `<hook>.bak.<时间戳>`。**hook 只是本地防线**：挡不住 `--no-verify`、别的机器、平台网页直接编辑，所以 DoD 清单仍是主判据。回归测试在 `scripts/test-hooks.sh`（断言的写法是成对的：该拒的必须拒，该放的必须放）。

### 2b. 并行工作时先占版本号

多会话 / 多 Agent 同时开发，最怕两个人各自认为自己是 `v1.2.0`——直到打 tag 才炸，而那时 `implemented/`、`changelog.md`、时间线三处都已经按错号写完了。

```bash
cd /path/to/your-project
./scripts/version-claim.sh claim v1.2.0 --topic "支付回调补重试"   # 先占号，成功才能开工
./scripts/version-claim.sh next                                      # 只看下一个可用号
./scripts/version-claim.sh land v1.2.0                               # 打完 tag 后登记落地
```

仲裁点是**共享远端**：两个基于同一父提交的推送，后到者必被 `non-fast-forward` 拒掉——这就是 CAS，不需要任何锁服务。占号提交只改 `docs/versions/registry.md` 一个文件，**不碰你的工作区、不切分支**。

> **`worktree` 不能替代占号**。worktree 共享同一个 `.git`，refs 与 stash 都不隔离：A worktree 建的 tag，B 立刻能看到，再建同名直接 `fatal: tag already exists`。它只隔离工作区与索引。正确顺序是「**远端占号 → 开 worktree 施工 → 在 worktree 里 land/commit/tag**」。
>
> 任务还没走到发版、只是要几个会话各改各的：用 [`parallel-work`](./skills/parallel-work/) 的 `task-worktree.sh new <task-id>`。它给每个任务开独立分支与 worktree，并留下本地台账与交接块；它**不抢版本号**，发版时仍按上面的顺序先占号。

### 3. 按工序跑第一个诉求

打开项目里的 `docs/WORKFLOW.md`，照 S0 → S10 走：人写 `note.md` → agent 澄清/PRD/设计/测试/计划 → 编码 → **S6.5 提交打 tag 推送** → 测试 → 人确认发布 → 归档 → 复盘。

---

## 仓库结构

```
yunbian/                          # 仓库根（本项目）
├── README.md                     # 本文件：总览与快速上手（中文完整版）
├── README.en.md                  # 英文摘要：定位、安装、宿主可用性（细节仍以中文版为准）
├── AGENTS.md                     # 给 AI：在本仓库工作 / 新增 skill 的规范
├── CHANGELOG.md                  # 仓库级变更记录（tag↔版本唯一真源）
├── LICENSE                       # MIT 许可证
├── CONTRIBUTING.md               # 贡献路径与本地验收清单
├── CODE_OF_CONDUCT.md            # 贡献者行为准则
├── SECURITY.md                   # 漏洞报告渠道与响应约定
├── ROADMAP.md                    # 候选 skill 优先级（P0–P3）
├── docs/
│   ├── 它到底解决什么问题.md      # 面向决策者：全景工序图、人机分工、边界（做不到什么）、定制与反馈
│   ├── 使用指南-人.md             # 详细：安装、初始化、日常使用、升级、排错
│   ├── 使用指南-AI.md             # AI 加载与执行规范、触发条件、边界
│   ├── 新增-skill-规范.md         # 多 skill 扩展：目录结构、命名、验收
│   ├── 跨工具适配矩阵.md           # 逐宿主路径/坑/验证状态，含来源（判断"能否装到我的 AI"看这里）
│   └── 8家实测清单.md              # 实测证据：哪家客户端自证加载、哪家只验落点
├── skills/
│   └── eng-workflow/           # 单个 skill（自包含：SKILL.md + references + assets + scripts）
│                                 # 每个 skill 另有 README.md（市场卡片正文）与 LICENSE（随包授权凭证）
├── .claude-plugin/
│   └── marketplace.json          # Claude 插件市场清单：7 个 skill 各一条，仓库即市场
├── scripts/
│   ├── install.sh                # 装 skill 到用户级/项目级，支持 --host 多宿主（并写 .install.json 记录来源）
│   ├── verify.sh                 # skill 包自检（结构、frontmatter 合规、版本一致、README 引用、市场资产）
│   ├── portable.sh               # 摊平成单文件 Markdown，供不支持目录结构的宿主使用
│   ├── pack-skill.sh             # 单 skill 打 zip（体检 + 版本号交叉校验），供需要 zip 的市场使用
│   ├── release.sh                # 幂等的打 tag + 推送（可重复执行，不报 already exists）
│   ├── push-main.sh              # 发版后补推 main（幂等、不 force push）
│   └── test-*.sh                 # 各脚本回归测试（本地 bare 仓库 / 临时 HOME，不碰网络）
└── .github/
    ├── ISSUE_TEMPLATE/           # bug / 新能力 / 使用经验 三类模板
    ├── PULL_REQUEST_TEMPLATE.md  # PR 验收清单
    └── workflows/
        ├── verify.yml            # CI 门禁：自检 + 端到端生成（ubuntu / macOS 双跑，只读）
        └── release-meta.yml      # 发版元数据：CHANGELOG 校验 + 打 tag 自动建 Release（含写权限）
```

**设计原则**：每个 skill 目录**自包含**——`SKILL.md` 是入口，`references/` 是方法论，`assets/` 是可复制模板，`scripts/` 是自动化。不跨 skill 依赖，复制一个目录就能用。

---

## CI 门禁

推送到 `main`、打 `repo-v*` tag、或在 PR 上，CI 会跑同一套检查（`ubuntu-latest` 与 `macos-latest` 双跑，`bash` 3.2 与 5.x 全覆盖）：

| 步骤 | 内容 | 对应 |
|------|------|------|
| 仓库脚本语法 | `bash -n scripts/*.sh` | 防低级语法错误 |
| skill 包自检 | `./scripts/verify.sh` | 结构 / frontmatter / 版本三处一致 / 脚本语法 / README 内部引用 / 市场分发资产 |
| 打 tag 脚本回归 | `./scripts/test-release.sh` | `release.sh` 的可重入契约（重复执行不报 already exists、不移动已有 tag） |
| 端到端生成 | `init_doc_system.py` → `verify_doc_system.py`（临时目录，full 与 lite 双跑） | 防"模板看着对、生成就断链" |
| CHANGELOG 校验 | `./scripts/verify-changelog.py` + 校验器自测 | 标题/倒序/日期/条目/tag 对应；派生 Release 与 tag 消息的前提 |
| 自动建 Release | 打 `repo-v*` tag 时由 `release-meta.yml` 建（已存在则只更新正文） | 防"推了 tag 却没 Release"，与 `release.sh` 同样幂等 |

**红灯即打回**——CI 失败不进入后续工序。本地提交前先跑：

```bash
./scripts/verify.sh
./scripts/test-changelog.sh   # CHANGELOG 校验器自测
```

> 验收口径随模式走：`init` 用什么 `--mode`，`verify` 就用什么 `--mode`（lite 不要求被跳过的 `config/`、`help/`）。两者不一致时校验会误报缺文件。

---

## 发版（打 tag）

用 `scripts/release.sh`，不要手写 `git tag -a ... && git push`：

```bash
./scripts/release.sh repo-v1.1.4 --dry-run   # 先看会做什么
./scripts/release.sh repo-v1.1.4             # 建 tag + 推送（消息自动取自 CHANGELOG 条目）
```

它是**可重入**的——同一条命令跑两次、或上次中途失败后重跑，都会收敛到同一结果：

| 情况 | 行为 |
|---|---|
| tag 不存在 | 建 annotated tag 并推送 |
| 本地已有且指向同一提交 | 跳过创建，继续推送；远程已同步则直接 0 退出 |
| 本地已有但指向别的提交 | 报错退出，**绝不移动**已存在的 tag |
| 远程已有但指向别的提交 | 报错退出，**绝不强推** |
| 远程已有同提交、仅消息字节不同 | 保留远程版本，提示后按已同步处理 |

退出码：`0` 成功（含"无需操作"）／`1` 状态冲突／`2` 参数错误。回归测试：`./scripts/test-release.sh`。

**发版后还要推分支**：`release.sh` 只推 tag，不推 `main`——发完版用 `scripts/push-main.sh` 补上，否则 `origin/main` 会落后于 tag 指向的提交（repo-v1.1.17 实际踩过）：

```bash
./scripts/push-main.sh --dry-run   # 先看会做什么
./scripts/push-main.sh             # 推 main 到 origin（幂等）
```

它同样可重入：已同步就 0 退出、绝不 force push、远端领先或分叉时报错不推、推完校验远端指向本地 HEAD。退出码同 `release.sh`。回归测试：`./scripts/test-push-main.sh`。

tag 消息默认取自 `CHANGELOG.md` 对应 `[repo-vX.Y.Z]` 条目：标题只有日期时取该节第一条；若该条首句以冒号收尾（内容全在缩进子项里），会自动拼上最浅层的前两条子项，避免消息断在"排查结论："这种半句话上。末尾仍不合适就用 `-m` 手写。

**发版后 Release 不用手建**：推 `repo-v*` tag 后 `release-meta.yml` 会从 CHANGELOG 同一章节取正文建 GitHub Release；已存在则只更新正文，不重复创建。所以发版的完整动作是三步：`release.sh` → `push-main.sh` →（CI 自动）建 Release。

因为正文与 tag 消息都从 CHANGELOG 派生，它的结构必须是机器可读的。提交前跑一次：

```bash
python3 scripts/verify-changelog.py     # 标题格式 / 倒序 / 日期真实 / 条目非空 / tag 一一对应
```

---

## eng-workflow 是什么

它解决五类问题：

**① 文档往哪放、谁是真源**
16 类文档（AGENTS 边界 / WORKFLOW 工序 / 接入盘点 / PRD / Design / 架构 ADR / 测试 / 审查体系 / note / blockers / 版本文档 / 版本中心 / 配置 / CI-CD / 帮助手册 / 视觉与设计资源）各有唯一落点，`docs/versions/README.md` 一张"信息 → 真源 → 读者"分工表杜绝双真源。Design 之下另有 `05-视觉方案.md`：色值/字号/间距/组件九态/图表规则收口一处，不让视觉约定散落在各专题里。

**图形化项目另有一套资源目录**（第 16 类）：`docs/assets/` 下分 `design-src`（设计稿源）/ `reference`（参考图与竞品截图）/ `ui-demo`（原型与视觉走查）/ `export`（切图与多倍图，再按 `web/miniprogram/android/ios` 分层）/ `icons` / `fonts` / `mockups`，`docs/versions/assets/` 按版本归档上线截图。不只给名字，还带**载体硬约束**：微信小程序主包 ≤ 2MB 且不支持 SVG、前端要 @1x/2x/3x、Android 密度桶、iOS @3x。每个子目录都有 `README.md` 占位——空目录 git 不跟踪，靠占位文件才真正落地。

**② 每个诉求按什么顺序跑、谁确认、何时放行**
`docs/WORKFLOW.md` 定义 11 阶段 + 1 道提交工序 + 1 个审查分支：

```
S0 备忘录 → S1 澄清(G1) → S2 PRD → S3 设计(G3) → S4 测试设计
→ S5 计划(G5 就绪门) → S6 编码 → S6.5 提交·打tag·推送
→ S7 测试(CI) → G7 发布门 → S8 部署(人工确认) → S9 归档 → S10 双闭环（命中累积量则升级 S10-R）
```

四道**人**门禁（必须留痕）+ 一道**机器**门禁（CI 红灯直接打回）+ 热修旁路 + 经验回流。

**③ 界面与图表怎么算合规**
`docs/design/05-视觉方案.md` 是视觉契约的唯一真源（设计稿只作参考）：令牌三层（primitive→semantic→component）、组件九态矩阵、图表硬约束（≤5 系列 / 轴标单位 / 柱图零基准 / 禁 3D 与双 Y 轴）、无障碍基线（4.5:1、焦点可见、44px 热区）、四断点退化规则。它在 S3 产出、G3 检查、S7 按清单验收、审查维度 D5 逐条核对——规定、约束、验收一条线走通。方法论见 `references/visual-spec.md`。

**④ 老项目怎么接进来**
代码写了两三年、文档散落甚至没有的项目，跑一次 `init` 只会得到空骨架，且旧索引与新文件并存（两份真源）。所以另有接入工序 A1–A5：只读摸底（`init_doc_system.py --audit`，不写盘）→ 盘点台账 → **人确认判废**（保留 / 合并 / 改写 / 废弃，禁用"待定"）→ 从代码反推模块与业务流程（每条带 `path:line`）→ 校准（孤儿文档 0）。业务流程用「业务 → 文档 → 代码入口」三角对照落表，方法论见 `references/adoption.md`。

**⑤ 累积了多少、该全面审一次了吗**
这套体系的每一道门禁都是**单版本视角**——G1 看需求、G3 看设计、G5 看就绪、CI 看红灯、G7 看能不能发。没有一处回答"最近这一段累积下来腐化到哪了"。于是这几类问题在流程里**没有任何发现机制**：

| 问题 | 为什么单版本门禁看不见 |
|---|---|
| 同类 bug 换个位置又出现 | 每次都当独立 bug 修掉，没有"这是第 4 次"的视角 |
| 测试全绿但断言不住 | 覆盖率只证明代码被执行，不证明结果被检查 |
| 依赖落后两个大版本 | 没人会在一个版本里顺手升 12 个 major |
| 性能每版慢 3% | 每版都在"正常波动"内，20 版后是 1.8 倍 |

共同特征：**每个版本单独看都合格，累积起来是腐化**。所以 S10 的第一步改成先判累积量——四类信号 **OR**（≥10 patch 版本 / ≥80 提交 / ≥5000 行代码增量 / ≥90 天），或任一**强制信号**（P0 事故 / 高危 CVE / 核心模块负责人变更 / 存量接入完成 / ≥180 天），命中则升级为 **S10-R 周期审查**。四类并联是因为单指标必被绕过（版本数被"一版塞很多改动"绕、提交量被 squash 绕、时间被"一直很忙"绕）。

审查的可执行性靠两件事：**触角**（写成 `grep` 什么、跑什么命令，不写"检查是否有风险"）+ **不合格信号**（每条触角配判据，否则结论无法判定）。测试有效性另用**变异抽验**——5 个变异注入核心模块，≥3 个存活即该模块测试无效。审查基准靠台账**锚点**（每次记 `from-sha..to-sha`，只追加不篡改），没有锚点就谈不上"累积"。方法论见 `references/audit-cycle.md`。

细节读 [`skills/eng-workflow/SKILL.md`](./skills/eng-workflow/SKILL.md)，方法论读其 `references/pipeline.md`、`references/adoption.md` 与 `references/audit-cycle.md`。

---

## 版本与约定

- 每个 skill 独立版本号（`skills/<name>/VERSION`），独立 `CHANGELOG.md`。
- 仓库打 tag 记录整体快照：`repo-vX.Y.Z`。
- 模板里的 `{{PROJECT_NAME}}` 由初始化脚本替换；`<!-- TODO -->` 由人按项目填充。

## 文档导航

| 我是谁 | 先读 |
|--------|------|
| **在决定要不要装**（想先看它能解决什么、做不到什么、出事找谁） | **[docs/它到底解决什么问题.md](./docs/它到底解决什么问题.md)**（含全景工序图、人机分工、边界、定制与反馈） |
| 第一次用 | [docs/使用指南-人.md](./docs/使用指南-人.md) |
| AI 助手 | [AGENTS.md](./AGENTS.md) + [docs/使用指南-AI.md](./docs/使用指南-AI.md) |
| 想加新 skill | [docs/新增-skill-规范.md](./docs/新增-skill-规范.md) |
| 想知道能不能装到我的 AI 上 | [docs/跨工具适配矩阵.md](./docs/跨工具适配矩阵.md)（逐家路径 / 坑 / 验证状态） |
| 只想看英文 | [README.en.md](./README.en.md)（英文摘要：定位 / 安装 / 宿主可用性） |
| 想看实测证据、谁验到什么程度 | [docs/8家实测清单.md](./docs/8家实测清单.md)（哪家做到客户端自证、哪家只验落点） |
| 想贡献 | [CONTRIBUTING.md](./CONTRIBUTING.md) · [ROADMAP.md](./ROADMAP.md) · [行为准则](./CODE_OF_CONDUCT.md) · [路线图讨论](https://github.com/PengCheng-H/yunbian/issues/1) |
| 报告漏洞 | [SECURITY.md](./SECURITY.md)（私有渠道，勿开公开 Issue） |
| verify 红灯怎么查 | [troubleshooting.md](./skills/eng-workflow/references/troubleshooting.md) |
| 看变更 / tag↔版本 | [CHANGELOG.md](./CHANGELOG.md) |
