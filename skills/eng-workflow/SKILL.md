---
name: eng-workflow
description: 为软件项目建立工程文档体系与人机协同交付流水线，并作为仓库任何改动的**流程总纲与路由层**：单一真源、AGENTS 边界、S0–S10 工序、阶段技能注册表、S10-R 周期审查、四道人门禁、多 Agent 版本号抢占、视觉规范、存量项目接入。触发：建体系（补文档、梳理老项目文档、建文档规范、AGENTS.md、编排研发流程、定期审查）；或用户要求「按流程/走工序/该走哪一步/谁确认/门禁是什么」；或一次改动涉及多个 skill 的边界（既动文档又动代码、既发版又改环境）需要有人指定先后。**具体执行不归这里**：审代码走 code-review、发版与抢号走 release-ops、开分支与 worktree 走 parallel-work、环境提升线路走 env-promotion、查文档问题走 doc-audit——本 skill 只回答「这一步该谁做、放在哪个阶段、过没过门禁」。命中即加载，按 WORKFLOW.md 与 AGENTS.md 定工序，不允许跳过阶段直接提交 main。
metadata:
  version: 2.0.5
  agent_created: true
  # 展示名真源，见 code-review/SKILL.md 里的长注释（各平台从哪读的不一样）。
  display_name_zh: 研发流程管理师
  display_name_en: Workflow Manager
  tagline_zh: 改代码要过哪几步、谁能签字、卡在哪——一张工序表说清，不用每次从零猜规矩
  tagline_en: One stage map for every change: who signs off, and where it can stall
---

# 研发流程管理师（Eng Workflow）

> 展示名：**研发流程管理师**。本 skill 原名为 `eng-doc-system` / 「工程文档体系构建器」，
> 2.0.0 起职责扩展为「仓库任何改动的流程总纲与路由层」并改名；
> 文档体系构建仍是它的产物之一，但不再是全部。

## Overview

把一套经过真实项目验证的"文档 + AI 协作"体系，低侵入地嵌入任意既有项目或新项目。产物是一个与代码仓库共存的独立 `docs/` 目录，加上根目录的 `AGENTS.md`（agent 边界规则）与 `DEPLOYMENT.md`（变更管控）。这套体系的核心不是"多写文档"，而是**给每一类信息指定唯一真源、给每一次改动规定同步义务、给每一个 agent 动作划定边界**。

理论底座：Diátaxis 四象限（教程 / 操作指南 / 参考 / 概念）、AGENTS.md 跨工具约定（地图而非手册、渐进式披露）、docs-as-code（Markdown 进 Git、静态站点在线阅读）、Keep a Changelog + SemVer（版本语义）、ADR（架构决策记录）。

## When to Use

- 用户想给一个"代码写好了但没文档"的既有项目补一套规范文档。
- **用户要求梳理存量项目的业务流程 / 代码功能 / 历史文档**，或问"接入后会不会把我原有的文档整理好"。
- 用户想把某个项目（如参考项目 gondola）的文档做法复制到其它项目。
- 用户要求建立 `AGENTS.md` / agent 边界 / 人机协作规则 / 阻塞清单 / 版本中心。
- 用户要求规定"界面怎么设计"或"图表怎么画"——配色/字号/组件状态/响应式/无障碍/数据可视化规范。
- 用户要求文档能"在线阅读"或"沉淀到飞书/Notion/语雀等知识库"。
- 用户询问"软件工程该怎么组织项目文档"并要求落地。

**第二类：已经确定要走工序时，用这张表把「一句话」落到具体阶段**

用户不会说"我要走工程流程"，他只会说「加个接口」「修个 bug」「把超时改成 30 秒」。这类话看起来只是一次普通编辑，实际上是一次要进仓库的变更——**本 skill 的价值不在于"抢到这句话"，而在于"这句话落到哪一步"**。

> **路由先于总纲（必须遵守，否则本 skill 会淹没专业 skill）**：遇到下列说法，先看有没有更专的 skill 能接——审代码走 `code-review`、发版/抢号走 `release-ops`、开分支/worktree 走 `parallel-work`、分支到环境的提升线路走 `env-promotion`、查文档问题走 `doc-audit`。**只有当请求跨多个 skill 的边界、或用户明确问"走哪一步/谁确认/门禁是什么"、或要建整套体系时，才由本 skill 主导。** 单一专业动作一律让给专业 skill，本 skill 不重复它们的规则。

表本身仍然适用——**无论是本 skill 还是别的 skill 主导**，改动的阶段归属按此表：

| 用户说的话 | 表面看是 | 实际是 | 必须先做的事 |
|---|---|---|---|
| 加个接口 / 加个页面 / 加个功能 | 写代码 | A/B 级改动 | 抢占版本号 → 开分支 + worktree → 改 → 验证 → 合并 |
| 修个 bug / 改个报错 / 顺手优化 | 小改 | A/B 级改动 | 同上；热修才走旁路 |
| 把超时改成 30 秒 / 调个参数 | 改一行 | A 级改动（可能影响行为） | 同上 + CHANGELOG 记录行为变化 |
| 加个环境变量 / 改配置 / 改 CI / 升级依赖 | 运维配置 | B 级改动，常被漏掉 | 同上 + 同步 `DEPLOYMENT.md` |
| 加个数据库字段 / 改表结构 / 写迁移 | 后端活 | C 级改动 | 同上 + 数据字典与回滚方案 |
| 更新已有文档 / 改 README / 补注释 | 写字 | 文档改动，同样进仓库 | 同上 + 真源不破 |

判断口径两句：
- **要不能不要走流程**：这次会话的产出会写进仓库吗？会，就必须走工序（不许因为"改动很小"跳过——小改动不拆分支恰恰是历史错乱的主要来源）。
- **走流程由谁主导**：单一专业动作 → 专业 skill；跨边界 / 问工序 / 建体系 → 本 skill。

第一句决定"要不要",第二句决定"谁来"。混在一起就会变成"全归我"。

## 版本自检（每次会话首次使用时跑一次）

副本是静态的，加载时不比版本。先跑一次自检，避免拿旧版骨架产出（历史上副本曾落后三个版本无人察觉）：`bash <skill目录>/scripts/skill_selfcheck.sh --quiet`。无输出（0）直接继续；退出 10 则把输出转告用户后**继续用当前版本**——更新由用户执行 `./scripts/install.sh <name>`，需新开会话才加载新版；标 `MAJOR` 先看 changelog（releases 页面 / 仓库根目录 `skills/eng-workflow/CHANGELOG.md`）的 BREAKING——变更记录不进安装副本，不占宿主上下文。**脚本只提示不改文件**（副本不在 git 下，覆盖后定制不可恢复）。参数 `--quiet` / `--offline` / `--force`，同一会话只跑一次。

## Core Principles（贯穿全部产物，不可违背）

1. **唯一真源（Single Source of Truth）**：同一条信息只写一处，其余位置只放链接。版本信息分工表见 `references/doc-system-map.md`。
2. **地图而非手册**：`AGENTS.md` 控制在 100–200 行、**约 4000 token 以内**；`context.md` 约 1500 token 以内；两份合计约 6000 token 以内。只放导航与硬规则，细节拆到 `docs/` 并指路。超过就做渐进式披露。`verify_doc_system.py` 会按这三档报警告——注意**行数挡不住膨胀**：实测 154 行就能到 9648 token（表格与长句多），所以两把尺子都要有。
3. **人机同规**：AI 与人类遵守同一套边界；线上变更一律人工当次确认，确认话术必须精确。
4. **代码完成 ≠ 任务完成（DoD）**：按 A/B/C 改动分级，规定测试与文档的最小同步集合，并强制打 tag。
5. **文档与代码同仓、同 PR、同 tag**：Markdown 是源，站点与知识库是生成物，绝不在平台侧二次编辑造成双真源。
6. **低侵入**：只新增 `docs/`、根目录两个 md、可选 `.github/workflows/docs.yml`；不改动业务代码、不改变构建流程。
7. **存量必须有去向**（存量项目）：接入时每个既有 `.md` 必须落到「保留 / 合并 / 改写 / 废弃」之一，不允许"待定"，不允许旧索引与新骨架并存。这条是原则 1 在存量项目上的必要条件——不盘点就接入，必然产生两份真源。
8. **单版本合格 ≠ 体系健康**：每道门禁都只看"这次改动对不对"，而腐化是累积出来的——同类 bug 换位置又出现、测试全绿但断言不住、依赖落后两个大版本、每版慢 3%。这类问题必须有跨版本视角 + 触发点（S10-R），否则"等有空全面审一次"永远不会发生。判据要四类信号 OR（单指标必被绕过），锚点要落台账（没锚点就谈不上"累积"）。

## 文档体系总览（16 类）

| # | 文档 | 落点 | 作用 |
|---|------|------|------|
| 0 | 人机协同流水线 | `docs/WORKFLOW.md` | 工序地图：接入前置 A1–A5、S0–S10 + S6.5 提交工序 + **S10-R 周期审查**、四道人门禁 + CI 机器门禁、热修旁路、门禁留痕、双闭环 |
| 0.5 | 接入盘点 | `docs/adoption/00-接入盘点.md` | 存量项目台账：既有文档去向、代码反推、业务流程三角对照、判废决议留痕 |
| 1 | Agent 边界规则 | `AGENTS.md` + `docs/delivery/变更管控.md` | 权限清单、确认话术、DoD、tag 规范 |
| 2 | PRD | `docs/prd/` | 需求、角色用例、验收标准、优先级 |
| 3 | Design | `docs/design/` | 技术设计、专题方案、视觉方案、**性能基线**、审计手册、规范 |
| 4 | 架构 | `docs/architecture/`（或 design/01） | 架构图、技术栈、ADR、模块边界 |
| 5 | 测试 | `docs/testing/` | 测试分层、用例、执行报告、**测试有效性体检**（变异抽验） |
| 5.5 | **审查体系** | `docs/audit/` | **跨版本体检**：审查基线（三档深度 + D1–D9 触角）、审查台账（触发判据 + 累积量 + 锚点）、报告模板 |
| 6 | 人机协作备忘录 | `docs/note.md` | 未实现概述、待决项、暂缓项、人工事项索引 |
| 7 | 阻塞清单 | `docs/blockers.md` | 需人工干预事项的唯一权威清单 |
| 8 | 版本文档 | `docs/versions/`（implemented / planned / archive）+ `changelog.md` | 已实现归档、未实现计划、变更日志 |
| 9 | CI/CD | `.github/workflows/ci.yml` + `docs/cicd/` | 流水线、发布流程、回滚决策 |
| 10 | 配置清单 | `docs/config/` | 环境变量、开关、三环境差异、密钥位置（不写明文）、**依赖与供应链基线** |
| 11 | 帮助手册 | `docs/help/` + 应用内 `/help` | 内嵌 Markdown、面向终端用户 |
| 12 | 版本中心 | `docs/versions/` + 应用内 `/releases` | 面向用户/客户的"改了什么" |
| 13 | 视觉与设计资源 | `docs/assets/` + `docs/versions/assets/` | 设计稿源、参考图、UI Demo、切图/多倍图、图标、字体、样机；带载体硬约束（小程序包体积/不支持 SVG）与命名规则 |

另有一份生成物 `docs/.doc-system.json`：记录这套骨架由**哪一版 skill** 生成（version / mode / generated_at / history）。skill 升级后，`verify_doc_system.py` 据此判断项目骨架是否需要迁移——没有它就只能知道 skill 副本旧了，看不出项目文档过不过时。`--force` 重生成会更新 version，增量补齐只追加 history 而不谎报升级。

完整目录树与单一真源矩阵：`references/doc-system-map.md`。

## 运行期工序（装好之后）

初始化一次；之后每个诉求按生成的 `docs/WORKFLOW.md` 走：S0 备忘录 → S1 澄清(G1) → S2 PRD → S3 设计(G3) → S4 测试设计 → S5 计划(G5) → S6 编码 → S6.5 提交·打tag·推送 → S7 测试(CI) → G7 发布门 → S8 部署(人工确认) → S9 归档 → S10 双闭环。四道人门禁（G1/G3/G5/G7，留痕）+ 一道机器门禁，热修旁路 + 经验回流；S6.5 每个可发布单元仅一个 tag（功能 vX.Y.Z / 纯文档 docs-vX.Y.Z 分号段）并推送全部远端核验。S10 先判累积量：四类信号（版本数/提交量/代码增量/时间）OR 或强制信号（P0 事故/高危 CVE/负责人变更/存量接入/≥180 天）命中，即升级 S10-R 周期审查（不新增 S 编号）。细节见 `references/pipeline.md` 与 `references/audit-cycle.md`。

## Workflow（初始化，按顺序执行）

### Step 0 — 判定绿地还是存量（决定后面有没有 A1–A5）

- **绿地**（无既有 `docs/`、无历史设计文档）：直接进 Step 2。
- **存量**（已有代码 + 已有 `/docs`、散落的 `*.md`、旧 README、会议记录）：**必须先跑接入工序**，否则生成的骨架与旧文档并存，等于两份真源。

判断依据：目录里有没有 `docs/*.md`、根 `README.md` 之外的 `*.md`、`*.docx`。有一项即为存量。

### Step 1 — 勘察/摸底
- 存量项目跑只读摸底，拿到盘点草稿（不写盘）：
  `python3 scripts/init_doc_system.py <项目根目录> --audit`
  输出含：既有 md 清单（首标题/行数/是否被索引引用）、代码模块、技术栈信号、CI 配置，以及三类需人决定的事（已改动冲突 / 孤儿文档 / 已生成未改动）。
- 绿地项目只需识别技术栈、目录结构、根文档、CI 配置。
- 找参考项目（用户提到的项目）里值得复用的规范：先读其 `AGENTS.md`、`docs/README.md`、`docs/versions/README.md`、`docs/blockers.md`。
- 判断项目是否有"用户可见功能"以决定是否生成帮助手册与版本中心。

### Step 2 — 确定文档策略（问用户或按默认值）
- 默认：全部 16 类都生成骨架，内容按项目实际填充，未知处留 `<!-- TODO -->`。
- **先确认项目形态**：问一句"这个项目有没有界面"，据答案决定 `--ui`。
  - 涉界面（浏览器端前端 / 微信小程序 / 原生 App / 桌面端）→ `--ui yes`（不给也是这个默认）：生成 `docs/assets/` 整套资源目录与 `docs/design/05-视觉方案.md`，并**必须问清载体**，把小程序主包 ≤2MB、总包 ≤20MB、不支持 SVG、多倍图、图标格式这些约束落进视觉方案 §8。这些超了是构建失败级，不是优化建议。
  - 不涉界面（纯后端 / CLI / SDK / 定时任务 / 库）→ `--ui no`：上述产物都不生成，文档里指向它们的链接降级为纯文本，`verify` 也不再提醒视觉规范。
- 在线阅读：默认给"应用内嵌 /help"（markdown-it + `import.meta.glob`）；若用户想要独立站点，按 `references/online-reading.md` 选 VitePress/MkDocs/Docusaurus。
- 知识库：默认不接；用户说要接飞书/Notion 时按 `references/knowledge-base.md`。

### Step 3 — 生成骨架
- 运行 `python3 scripts/init_doc_system.py <目标项目根目录> [--name 名称] [--mode full|lite] [--ui yes|no]`。
- `--ui` 写进台账 `docs/.doc-system.json` 的 `ui` 字段，`verify` 据此决定要不要管视觉这一块；事后改主意用 `--ui yes` / `--ui no` 重跑即可补齐或裁剪。
- 脚本从 `assets/doc-kit/` 复制模板，替换 `{{PROJECT_NAME}}` 等占位符，创建全部目录与 README 索引；不覆盖已存在的同名文件（除非 `--force`）。
- `WORKFLOW.md.tpl` 会生成 `docs/WORKFLOW.md`（接入前置 + 11 阶段 + S6.5 提交工序 + 门禁 + 热修 + 双闭环）；生成后按项目真实分支模型/tag 号段/远端名填充其 `<!-- TODO -->`。
- 手工补充：把勘察到的真实技术栈、命令、配置键填进对应模板。

### Step 3.5 — 存量项目：完成 A1–A5（不可跳）
- **A2 盘点**：把 Step 1 的草稿并入 `docs/adoption/00-接入盘点.md`，逐个旧文档登记去向。
- **A3 判废必须人确认**：保留 / 合并 / 改写 / 废弃 四选一，禁用"待定"。废弃项移入 `versions/archive/`，不删除。
- **A4 反推**：从代码反推模块边界、接口、数据模型、配置项、业务流程，写进 `design/01`、`architecture/01`、`prd/03`。只写代码能证明的，每条带 `path:line`，推断项进 `blockers.md`。
- **A5 校准**：`verify_doc_system.py` 通过 + 孤儿文档 0。方法论见 `references/adoption.md`。

### Step 4 — 写入边界规则
- 按 `references/agent-rules.md` 定制 `AGENTS.md` 的 8 个标准章节（0 边界/1 概述/2 仓库结构/3 约定/4 命令/5 编码规范/6 文档导航/7 有意偏离/8 工作流与 DoD）。
- 写 `DEPLOYMENT.md`：-action 边界表 + 确认话术 + 判断流程。

### Step 5 — 建立单一真源与索引
- 填 `docs/README.md` 总索引。**必读只有两份**：`AGENTS.md` + `context.md`；`WORKFLOW.md`、`versions/README.md`、`versions/registry.md` 一律列进「按阶段查」并写清什么时候读。别把五份都标成 ★ 必读——那是每次会话 8k+ token 的白开销，且四处口径不一致本身就是双真源。同时保留"目录↔工序 S 阶段对应"表。
- 填 `docs/versions/README.md` 的版本信息分工表（这是防止文档腐烂的关键）。
- 填 `docs/context.md`（当前状态快照，只写"现在是什么样"）、`docs/note.md`、`docs/blockers.md`。

### Step 6 — 在线阅读与知识库（按需）
- 应用内嵌：按 `assets/doc-kit/help/README.md` 接入 markdown-it + glob 渲染，章节目录用 `config.ts` 元数据。
- 独立站点：按 `references/online-reading.md` 选型，直接用 `assets/doc-kit/docsite/` 的 VitePress / MkDocs 配置骨架（只读 `docs/` 真源）。
- 飞书同步：按 `references/knowledge-base.md` 与 `scripts/sync_feishu.py` 做单向"生成覆盖"，绝不双向 diff。

### Step 7 — 验收
- 用 `scripts/verify_doc_system.py <项目根目录> [--mode full|lite]` 检查必备文件、索引链接、孤儿文档、占位符残留、AGENTS.md 行数、接入盘点表结构。`--mode` 须与初始化时一致（lite 不要求被跳过的 `config/`、`help/`）。报告头会写明"模式"与"涉界面"，别把"没有视觉警告"当成"视觉已补齐"——若台账 `ui=false`，那是本来就不要求。
- **孤儿文档必须为 0**：`docs/` 下每个 `.md` 都要被某个索引链到；这是"只做骨架、没做接入"的直接证据。
- 输出给用户：生成了什么、需要人工补什么、如何在线看、如何接知识库；存量项目另附"盘点结论 + 待确认项"。

## Bundled Resources

> **按需查表，不必通读**：下面 11 份 references 合计约 39k token（近 13 万字符），一次全读会吃掉半个上下文。
> 按 Step 里指到的文件名，只读相关章节——用 `grep -n '^##'` 先看目录，再 `sed -n 'a,bp'` 取段。
> 体量大的几份：`doc-templates.md` 27.8KB、`pipeline.md` 15KB、`doc-system-map.md` / `agent-rules.md` 14.5KB、`visual-spec.md` 13.4KB、`audit-cycle.md` 11.6KB。
> 拿不准读哪份时，先看 Step 1–7 与 Core Principles（都在本文件内），再到 references 里定位细节。

- `references/adoption.md` — **存量项目接入**：A1–A5 工序、判废四选项（保留/合并/改写/废弃）与判据、代码反推五张来源表、业务流程三角对照、校准验收、七条反例。
- `references/pipeline.md` — **运行期工序编排**：S0–S10 + S6.5、**S10-R 周期审查分支（含累积量判据与锚点）**、四道人门禁 + CI、门禁留痕、DoR/DoD、热修旁路、双闭环、追踪 ID、6 个定制字段、反模式与落地清单。
- `references/audit-cycle.md` — **周期审查方法论**：六类单版本看不见的累积型问题、为什么它是 S10 的分支而不是 S11、四类信号 OR 判据与阈值配置、强制信号、审查锚点与增量算法（含浅克隆陷阱）、三档深度、触角三原则、整改项分流、七条反模式。
- `references/doc-system-map.md` — 13 类文档的详细职责、目录树、单一真源矩阵、命名规范。
- `references/agent-rules.md` — AGENTS.md 八章模板要点、边界表、确认话术、A/B/C 分级、DoD 同步清单、tag 规范与版本号抢占、**会话边界与上下文开销**（三档体量上限、何时新开会话、提示缓存为什么让门禁成为天然断点）。
- `references/doc-templates.md` — PRD/Design/架构/测试/**审查体系**/版本/阻塞/配置/帮助手册各模板的正文骨架与编写规范（含 `audit/` 三件套分工、触角写法对照、性能基线与测试有效性体检）。
- `references/visual-spec.md` — **视觉方案规定层**：令牌分层（primitive→semantic→component）、组件九态矩阵、图表选型与数字格式、无障碍硬指标、响应式退化、视觉验收清单与反例。对应 `design/05-视觉方案.md` 模板与审查维度 D5。
- `references/online-reading.md` — 三种在线阅读方案的对比与落地（内嵌 / VitePress / MkDocs）。
- `references/knowledge-base.md` — 飞书/Notion/语雀/Confluence 集成方案、权限坑、单向同步原则。
- `references/troubleshooting.md` — **verify 红灯排查**：错误 vs 警告、孤儿文档、版本漂移、浅克隆、模板断链、体量超标各怎么查，按症状给可执行命令。
- `references/skills-integration.md` — **阶段技能注册与调用**：注册 ≠ 安装、`auto` / `suggest` / `manual` 三种模式、如何判定宿主已发现、安装命令写法、五个 skill 的交界与先后顺序、反模式。
- `assets/doc-kit/` — 可直接复制到目标项目的全部文档模板（含占位符），含 `docsite/` 在线站点（VitePress/MkDocs）骨架。
- `scripts/init_doc_system.py` — 一键生成文档骨架；`--audit` 为只读摸底（存量项目 A1，输出盘点草稿，不写盘）。
- `scripts/sync_feishu.py` — 飞书知识库单向同步脚本骨架（需用户填 app id/secret 与 space id）。
- `scripts/verify_doc_system.py` — 验收检查脚本。
- `scripts/skill_selfcheck.sh` — 版本自检：对比副本与上游（本地仓库 origin 分支优先，回退 GitHub API），落后则打印版本对比与更新命令（退出码 10）；24 小时缓存、离线降级、只提示不改文件。

## 提示词文案（不用 skill 时可直接复制）

完整的可复制提示词见 `assets/bootstrap-prompt.md`——一段话把需求、文档清单、约束、验收讲清楚，适合发给任意 AI 编程助手或贴到新项目的首个对话里。
