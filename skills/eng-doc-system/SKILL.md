---
name: eng-doc-system
version: 1.7.1
description: 为一个既有或新建软件项目建立一套独立的、软件工程风格的文档体系（docs/ 目录）与运行期交付流水线，包括存量项目接入（既有文档盘点与判废、业务流程与代码功能反推）、agent 边界规则、人机协同工序地图（S0–S10 + 提交工序、四道人门禁 + CI）、PRD、Design、架构、视觉方案（设计令牌/组件状态/图表与无障碍规范）、测试、人机协作备忘录、阻塞清单、版本归档与计划、CI/CD、配置清单、内嵌 Markdown 帮助手册与版本中心，并支持嵌入已有项目、在线阅读、对接飞书/Notion 等知识库。当用户要求"给项目补文档/给老项目梳理文档/建立文档规范/沉淀 AI 协作规则/搭知识库/文档体系/AGENTS.md/版本归档/编排研发流程/规定界面视觉与图表规范"或需要把某个项目的文档做法复制到别的项目时使用本 skill。
agent_created: true
---

# 工程文档体系构建器（Engineering Doc System）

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

## 版本自检（每次会话首次使用本 skill 前跑一次）

本 skill 装到项目或用户目录后是一份**静态副本**：`install.sh` 复制完即与仓库脱钩，加载时不会联网、不比版本。所以开工前先跑一次自检，避免拿旧版框架产出旧版骨架（历史上副本曾落后三个版本而无人察觉）：

```bash
bash <本 skill 目录>/scripts/skill_selfcheck.sh --quiet
```

判定与动作：

- **无输出（退出码 0）**：已是最新、24 小时内已确认无更新、或查不到上游（离线/无来源仓库）。**直接继续，不必追问**。
- **有输出（退出码 10）**：副本落后。把输出原样转告用户（副本版本 → 上游版本、变更级别、更新命令），然后**继续用当前版本完成任务**——不要为等更新中断。更新后需新开会话才加载新版。
- **提示标注 `MAJOR`**：边界与产物可能不兼容，告诉用户更新前先看 `CHANGELOG.md` 的 BREAKING 说明。

硬规则：**本脚本只提示，绝不自动修改任何文件**。更新必须由用户执行（`./scripts/install.sh <name>`）。副本不在 git 版本管理下，`rsync --delete` 覆盖后本地定制无法恢复，且会话中途换规则会让前后产物自相矛盾。

可用参数：`--quiet`（给 agent 用，只输出结论）、`--offline`（不联网）、`--force`（忽略 24 小时缓存）。同一会话只跑一次。

## Core Principles（贯穿全部产物，不可违背）

1. **唯一真源（Single Source of Truth）**：同一条信息只写一处，其余位置只放链接。版本信息分工表见 `references/doc-system-map.md`。
2. **地图而非手册**：`AGENTS.md` 控制在 100–200 行，只放导航与硬规则；细节拆到 `docs/`。超过就做渐进式披露。
3. **人机同规**：AI 与人类遵守同一套边界；线上变更一律人工当次确认，确认话术必须精确。
4. **代码完成 ≠ 任务完成（DoD）**：按 A/B/C 改动分级，规定测试与文档的最小同步集合，并强制打 tag。
5. **文档与代码同仓、同 PR、同 tag**：Markdown 是源，站点与知识库是生成物，绝不在平台侧二次编辑造成双真源。
6. **低侵入**：只新增 `docs/`、根目录两个 md、可选 `.github/workflows/docs.yml`；不改动业务代码、不改变构建流程。
7. **存量必须有去向**（存量项目）：接入时每个既有 `.md` 必须落到「保留 / 合并 / 改写 / 废弃」之一，不允许"待定"，不允许旧索引与新骨架并存。这条是原则 1 在存量项目上的必要条件——不盘点就接入，必然产生两份真源。

## 文档体系总览（14 类）

| # | 文档 | 落点 | 作用 |
|---|------|------|------|
| 0 | 人机协同流水线 | `docs/WORKFLOW.md` | 工序地图：接入前置 A1–A5、S0–S10 + S6.5 提交工序、四道人门禁 + CI 机器门禁、热修旁路、门禁留痕、双闭环 |
| 0.5 | 接入盘点 | `docs/adoption/00-接入盘点.md` | 存量项目台账：既有文档去向、代码反推、业务流程三角对照、判废决议留痕 |
| 1 | Agent 边界规则 | `AGENTS.md` + `docs/delivery/变更管控.md` | 权限清单、确认话术、DoD、tag 规范 |
| 2 | PRD | `docs/prd/` | 需求、角色用例、验收标准、优先级 |
| 3 | Design | `docs/design/` | 技术设计、专题方案、视觉方案、审计手册、规范 |
| 4 | 架构 | `docs/architecture/`（或 design/01） | 架构图、技术栈、ADR、模块边界 |
| 5 | 测试 | `docs/testing/` + `docs/audit/` | 测试分层、用例、执行报告、审计 |
| 6 | 人机协作备忘录 | `docs/note.md` | 未实现概述、待决项、暂缓项、人工事项索引 |
| 7 | 阻塞清单 | `docs/blockers.md` | 需人工干预事项的唯一权威清单 |
| 8 | 版本文档 | `docs/versions/`（implemented / planned / archive）+ `changelog.md` | 已实现归档、未实现计划、变更日志 |
| 9 | CI/CD | `.github/workflows/ci.yml` + `docs/cicd/` | 流水线、发布流程、回滚决策 |
| 10 | 配置清单 | `docs/config/` | 环境变量、开关、三环境差异、密钥位置（不写明文） |
| 11 | 帮助手册 | `docs/help/` + 应用内 `/help` | 内嵌 Markdown、面向终端用户 |
| 12 | 版本中心 | `docs/versions/` + 应用内 `/releases` | 面向用户/客户的"改了什么" |

另有一份生成物 `docs/.doc-system.json`：记录这套骨架由**哪一版 skill** 生成（version / mode / generated_at / history）。skill 升级后，`verify_doc_system.py` 据此判断项目骨架是否需要迁移——没有它就只能知道 skill 副本旧了，看不出项目文档过不过时。`--force` 重生成会更新 version，增量补齐只追加 history 而不谎报升级。

完整目录树与单一真源矩阵：`references/doc-system-map.md`。

## 运行期工序（装好之后每个诉求怎么跑）

初始化只做一次；之后每个诉求按生成的 `docs/WORKFLOW.md` 走 11 阶段 + 1 道提交工序：

```
S0 人写备忘录 → S1 澄清立项(G1) → S2 PRD → S3 设计(G3) → S4 测试设计
→ S5 计划(G5 就绪门) → S6 编码 → S6.5 提交·打tag·推送 → S7 测试(CI) → G7 发布门
→ S8 部署(人工确认) → S9 归档同步 → S10 双闭环回流
```

- **四道人门禁**（G1/G3/G5/G7，人决策 + 必留痕）+ **一道机器门禁**（CI，红灯直接打回 S6）。
- **两条旁路**：热修快速通道（P0 止血 → 最小热修 → 事后回流 S9）、复盘经验回流（回写 AGENTS.md 反例 / audit 基线 / 本 skill 模板）。
- **S6.5 不可省**：每个可发布单元有且只有一个 tag；功能 `vX.Y.Z` 与纯文档 `docs-vX.Y.Z` 分离号段；commit + tag 推送到全部远端并核验一致。

完整方法论、门禁留痕、DoR/DoD、反模式与定制字段见 `references/pipeline.md`。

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
- 默认：全部 14 类都生成骨架，内容按项目实际填充，未知处留 `<!-- TODO -->`。
- 在线阅读：默认给"应用内嵌 /help"（markdown-it + `import.meta.glob`）；若用户想要独立站点，按 `references/online-reading.md` 选 VitePress/MkDocs/Docusaurus。
- 知识库：默认不接；用户说要接飞书/Notion 时按 `references/knowledge-base.md`。

### Step 3 — 生成骨架
- 运行 `python3 scripts/init_doc_system.py <目标项目根目录> [--name 名称] [--mode full|lite]`。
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
- 填 `docs/README.md` 总索引（AI 必读：WORKFLOW.md 工序地图 + context.md / AGENTS.md / versions/README.md），并保留"目录↔工序 S 阶段对应"表。
- 填 `docs/versions/README.md` 的版本信息分工表（这是防止文档腐烂的关键）。
- 填 `docs/context.md`（当前状态快照，只写"现在是什么样"）、`docs/note.md`、`docs/blockers.md`。

### Step 6 — 在线阅读与知识库（按需）
- 应用内嵌：按 `assets/doc-kit/help/README.md` 接入 markdown-it + glob 渲染，章节目录用 `config.ts` 元数据。
- 独立站点：按 `references/online-reading.md` 生成 `docs-site/` 配置。
- 飞书同步：按 `references/knowledge-base.md` 与 `scripts/sync_feishu.py` 做单向"生成覆盖"，绝不双向 diff。

### Step 7 — 验收
- 用 `scripts/verify_doc_system.py <项目根目录> [--mode full|lite]` 检查必备文件、索引链接、孤儿文档、占位符残留、AGENTS.md 行数、接入盘点表结构。`--mode` 须与初始化时一致（lite 不要求被跳过的 `config/`、`help/`）。
- **孤儿文档必须为 0**：`docs/` 下每个 `.md` 都要被某个索引链到；这是"只做骨架、没做接入"的直接证据。
- 输出给用户：生成了什么、需要人工补什么、如何在线看、如何接知识库；存量项目另附"盘点结论 + 待确认项"。

## Bundled Resources

- `references/adoption.md` — **存量项目接入**：A1–A5 工序、判废四选项（保留/合并/改写/废弃）与判据、代码反推五张来源表、业务流程三角对照、校准验收、七条反例。
- `references/pipeline.md` — **运行期工序编排**：S0–S10 + S6.5、四道人门禁 + CI、门禁留痕、DoR/DoD、热修旁路、双闭环、追踪 ID、6 个定制字段、反模式与落地清单。
- `references/doc-system-map.md` — 13 类文档的详细职责、目录树、单一真源矩阵、命名规范。
- `references/agent-rules.md` — AGENTS.md 八章模板要点、边界表、确认话术、A/B/C 分级、DoD 同步清单、tag 规范。
- `references/doc-templates.md` — PRD/Design/架构/测试/版本/阻塞/配置/帮助手册各模板的正文骨架与编写规范。
- `references/visual-spec.md` — **视觉方案规定层**：令牌分层（primitive→semantic→component）、组件九态矩阵、图表选型与数字格式、无障碍硬指标、响应式退化、视觉验收清单与反例。对应 `design/05-视觉方案.md` 模板与审查维度 D5。
- `references/online-reading.md` — 三种在线阅读方案的对比与落地（内嵌 / VitePress / MkDocs）。
- `references/knowledge-base.md` — 飞书/Notion/语雀/Confluence 集成方案、权限坑、单向同步原则。
- `assets/doc-kit/` — 可直接复制到目标项目的全部文档模板（含占位符）。
- `scripts/init_doc_system.py` — 一键生成文档骨架；`--audit` 为只读摸底（存量项目 A1，输出盘点草稿，不写盘）。
- `scripts/sync_feishu.py` — 飞书知识库单向同步脚本骨架（需用户填 app id/secret 与 space id）。
- `scripts/verify_doc_system.py` — 验收检查脚本。
- `scripts/skill_selfcheck.sh` — 版本自检：对比副本与上游（本地仓库 origin 分支优先，回退 GitHub API），落后则打印版本对比与更新命令（退出码 10）；24 小时缓存、离线降级、只提示不改文件。

## 提示词文案（不用 skill 时可直接复制）

完整的可复制提示词见 `assets/bootstrap-prompt.md`——一段话把需求、文档清单、约束、验收讲清楚，适合发给任意 AI 编程助手或贴到新项目的首个对话里。
