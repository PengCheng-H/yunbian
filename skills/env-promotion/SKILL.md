---
name: env-promotion
description: 环境提升线路规范：定义开发、测试、预发、生产之间的分支拓扑与代码提升路径，覆盖合并方向、提升准入条件、环境签核、回灌规则与热修旁路。触发：分支模型、GitFlow、trunk-based、develop、release 分支、测试分支、预发环境、环境提升、分支合并线路、代码怎么上生产、hotfix 回灌、多环境部署分支。命中上述触发词必须先加载本 skill，不得只凭项目规则摘要或既有经验跳过。
metadata:
  version: 1.0.3
  agent_created: true
  # 展示名真源，见 code-review/SKILL.md 里的长注释（各平台从哪读的不一样）。
  display_name_zh: 部署管理师
  display_name_en: Deployment Manager
  tagline_zh: 代码从测试到线上，谁往哪条分支合、谁签字、出事怎么回滚，一条线路管到底
  tagline_en: Branch topology, sign-off gates, and rollback from test to production
---

# 环境提升线路（Environment Promotion）

## Overview

多环境团队最常见的混乱不是"不会 Git"，而是**没有一张公认的线路图**：谁往哪条分支合、合之前要满足什么、生产上的热修要不要回灌到测试分支、发布分支什么时候可以删。这些一旦靠口头约定，并行任务越多越容易在某次合并里崩掉。

本 skill 把"代码从任务分支走到生产"画成一条有方向、有准入、有回灌的线路，并给出可执行的检查与记录。

理论底座：分层的分支拓扑（GitFlow / trunk-based 是其两个极端）、**单向提升与显式回灌**、环境即准入约束（代码能进某个环境，必须是它先满足该环境的门禁）。

**边界先行**：任务分支怎么开、worktree 怎么隔离，归 `parallel-work`；版本号怎么抢、tag 怎么打、发了怎么回滚，归 `release-ops`；工序门禁与人工确认话术归 `eng-workflow`。本 skill 只回答**分支与环境之间怎么走、走之前要什么、走完要不要回灌**。

## When to Use

- 用户说"我们有 develop / test / release / main，不知道怎么定规矩"。
- 要回答"代码从开发到上生产要经过哪些分支、每步谁来批"。
- 线上热修后不知道要不要回灌、怎么回灌。
- 环境分支越堆越多、说不清哪条能删、哪条是现行发布线。
- 团队从 GitFlow 迁 trunk-based（或反向），需要一份迁移判据。

不适用：单人单环境的仓库；只管打 tag 不管分支（走 `release-ops`）；只管单任务空间隔离（走 `parallel-work`）。

## Core Principles

1. **提升单向，回灌显式**：代码只沿 任务→开发→测试→发布→生产 单向走；反向只能通过明确的回灌动作（通常是 hotfix 或主干修复），不允许"随手从生产分支往测试分支 merge 一把"。
2. **一条分支一个环境职责**：分支存在的意义是承载一个环境的准入状态。若两条分支部署到同一环境，其中一条就是冗余，应合并或删除。
3. **准入先于合并**：合进某条环境分支，等于宣称"这份代码能进那个环境"。因此门禁（测试、审查、签核）必须在合并前完成，不能"先合进去再补测"。
4. **长命分支必须有回收判据**：`develop` / `release` 这类分支若不写删除时间点，必然演化成第二个默认分支，让"什么是生产版本"失去唯一答案。
5. **线路写进仓库，不写在人脑里**：拓扑、方向、门禁落点必须有一份仓库内文档作为唯一真源，且与 CI / 分支保护配置对齐。
6. **改变线路是架构决策**：分支模型一旦被下游 CI、部署脚本、保护规则依赖，改它就是改系统契约，需要记录并通知，不是随手重命名。

## 产物总览

| 产物 | 落点 | 作用 |
|------|------|------|
| 线路脚本 | `scripts/promotion.sh` | 校验某次提升是否合规（方向、基线、脏工作区、已合并判据），只读不改仓库 |
| 脚本自测 | `scripts/test-promotion.sh` | 在临时仓库验证方向拦截、未合并拦截、幂等检查 |
| 拓扑与线路 | `references/topology.md` | 三种线路（简化 GitFlow / trunk-based / 环境分支）的取舍与图示 |
| 提升准入 | `references/promotion-gates.md` | 每条边（边 = 一次提升）的准入条件、签核与留痕 |
| 回灌与热修 | `references/backflow.md` | 何时回灌、回灌方向、冲突与漂移的处理 |
| 提升记录模板 | `assets/promotion-record.md.tpl` | 一次提升的可追溯记录 |

## Workflow

> **先加载再动手**：命中「When to Use」的场景时必须先把本 skill 加载进会话，不得只凭项目规则摘要或既有经验跳过。

### Step 1 — 判定线路形态

按团队规模、发布节奏、是否需要并行维护多个线上版本，在 `references/topology.md` 的三条线路里选一条：

- **简化 GitFlow**：有明确测试期与发布窗口，需要 `release/*` 做稳定化。
- **trunk-based**：持续发布、有功能开关、测试靠自动化而非分支。
- **环境分支**：部署强绑定分支（常见于传统运维环境），代价是合并次数多。

- 产物：一句写明的线路形态 + 分支清单（含职责与生命周期）。
- 验收：每条分支都能回答"它部署到哪个环境、谁往里合、什么时候删"。

### Step 2 — 把线路写成仓库内唯一真源

通常落在项目的 `docs/WORKFLOW.md` 或 `DEPLOYMENT.md`，形如一张方向表（`from → to`、准入、签核人）。同时对齐分支保护规则与 CI 触发条件。

- 产物：分支拓扑表 + 分支保护配置说明。
- 验收：文档里的每条边都能在仓库配置里找到对应约束，反之亦然。

### Step 3 — 每次提升走检查

```bash
./scripts/promotion.sh check <from-ref> <to-ref> --expect-merged
```

脚本只做只读校验：分支是否存在、`from` 是否已包含 `to` 的基线、工作区是否干净、是否已合并；不执行 merge，不 push。

- 产物：通过/拦截结论与原因。
- 验收：拦截原因具体到"哪条判据不过"，不是笼统失败。

### Step 4 — 合并与留痕

按线路方向执行合并（PR / MR 优先），并在 `assets/promotion-record.md.tpl` 落一条记录：谁、何时、哪条边、基于哪个提交、门禁结论。

- 产物：合并提交 + 提升记录。
- 验收：能从记录反查这次提升对应哪个版本、哪次测试、谁签核。

### Step 5 — 处理回灌与收口

生产上的 hotfix 合并后，按 `references/backflow.md` 判定回灌目标与顺序，**先回灌再删分支**；发布分支达到回收判据后删除。

- 产物：回灌提交 + 分支回收记录。
- 验收：主干与测试分支没有落在生产之后；已删分支的提交仍可从历史找回。

## Bundled Resources

- `references/topology.md` — 三条线路的拓扑、方向、适用条件与迁移判据。
- `references/promotion-gates.md` — 每条提升边的准入、签核人、留痕落点与反模式。
- `references/backflow.md` — 回灌触发条件、方向、顺序、冲突与漂移处理。
- `assets/promotion-record.md.tpl` — 一次环境提升的可追溯记录模板。
- `scripts/promotion.sh` — `check` / `map` / `record`，只读校验提升合规性。
- `scripts/test-promotion.sh` — 临时仓库端到端自测。

## 边界

**能做**：线路选型、分支职责与生命周期定义、提升准入判据、回灌规则、合规检查脚本、提升留痕。

**不能做**：替你执行 merge / push / 改分支保护（仓库配置属人工动作）；抢版本号或打 tag（归 `release-ops`）；定义工序门禁与确认话术（归 `eng-workflow`）；开任务分支与 worktree（归 `parallel-work`）。

> 脚本是可移植骨架：分支名用参数传入，不假设 `develop` / `main` 这类固定命名；线路本身必须按项目实际改写，不要照抄示例。