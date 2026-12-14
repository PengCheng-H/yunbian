---
name: release-ops
description: 工程发版操作：幂等打 tag、推分支、版本号抢占、号段登记、变更单、回滚决策、灰度放量。触发：发版、打 tag、推版本、版本号冲突、多 Agent 抢号、新开号段、号段登记、号段断档、回滚、灰度、hotfix。命中上述触发词必须先加载本 skill，不得只凭项目规则摘要或既有经验跳过。
metadata:
  version: 1.1.2
  agent_created: true
  # 展示名真源，见 code-review/SKILL.md 里的长注释（各平台从哪读的不一样）。
  display_name_zh: 发版管理师
  display_name_en: Release Manager
  tagline_zh: 重跑发版不报 already exists，两个 AI 同时发版不抢版本号，推了 tag 不忘推分支
  tagline_en: Idempotent tagging, version claiming, and safe rollback
---

# 发版管理师（Release Manager）

## Overview

把"发一次版"从一串手写 git 命令变成**可重复执行、有仲裁、能回滚**的工程动作。理论底座：SemVer + Keep a Changelog、CAS（用远端 refs 当分布式锁）、幂等设计、金丝雀发布。

本 skill 只回答"**怎么安全地把一个版本发出去、发错了怎么收**"。信息放哪、工序走到哪一步才发、谁确认——这些归 `eng-workflow`，本 skill 被它在 S6.5 / S8 引用，不复制它的门禁规则。

## When to Use

- 用户说"发版 / 打 tag / 推个版本 / 这次该升到 vX.Y.Z"。
- 多个会话 / Agent 并行开发，担心抢同一个版本号或 tag。
- 发版脚本重复执行报 `already exists`，或推送中途失败不知能否重跑。
- 线上出问题，要决策"回滚还是前滚热修"。
- 需要灰度放量、变更单、发版检查清单。

## Core Principles

1. **幂等优先**：同一条命令跑一次和跑两次收敛到同一结果；任何一步失败，重跑即可，不需要人工清理现场。
2. **绝不移动已存在的 tag**：tag 一旦 push 就是别人的；本地已有但指向不同提交、远程已有但指向不同提交，一律报错退出，不 `--force`。
3. **先占号再动工**（多 Agent 场景）：版本号是全局唯一资源，用共享远端的 non-fast-forward 当分布式锁，不用额外锁服务；worktree 不隔离 refs，不能替代占号。**号段本身就是资源**：新开一条号段必须登记，未登记的号段没有防撞号作用，只是看起来有。**一个提交只打一条号段的 tag**，"既改代码又改文档"归属功能版，不再额外打文档号。
4. **tag 与分支分开推**：打 tag 和推分支是两件事；漏推分支会导致 `origin/main` 落后于 tag（本规范出处仓库 repo-v1.1.17 真实踩过）。
5. **发版 = 一次可追溯事件**：变更单、tag 消息、CHANGELOG、归档四者对齐，tag 消息取自 CHANGELOG 条目，不在多处手写。
6. **回滚也是一次发版**：回滚不删 tag、不改历史，而是发一个新版本把状态移回去，并保留事故记录。

## 产物总览

| 产物 | 落点 | 作用 |
|------|------|------|
| 发版脚本 | `scripts/release.sh` + `scripts/push-main.sh` | 幂等打 tag、补推分支 |
| 版本号抢占 | `scripts/version-claim.sh` | CAS 占号 / 落地登记 |
| 变更单 | `assets/CHANGELOG-条目.tpl` | 发版事件的可追溯记录 |
| 回滚决策 | `references/rollback.md` | 回滚 vs 前滚的判断树 |
| 灰度策略 | `references/canary.md` | 放量阶梯与熔断信号 |

## Workflow

> **先加载再动手**：命中「When to Use」的场景时必须先把本 skill 加载进会话，不得只凭项目规则摘要或既有经验跳过。

### Step 1 — 确认号段已登记，再判定改动级别与版本号

**先看号段，再看号。** 若这次要用一条**尚未登记**的号段（如为文档另起 `docs-vX.Y.Z`），先把它登记进版本登记表——写清前缀、起始号、用途、责任人。未登记的号段不参与防撞号，等于开了一条无人值守的计数线。实测反例：`docs-v1.0.x` 已用到 81，登记表里零记载，registry 只覆盖了三分之一的号段却毫无提示。

再按 SemVer：破坏性 = MAJOR，新增能力 = MINOR，修正 = PATCH。先看已有 tag 与 CHANGELOG，确认目标号未被占用（见 `references/versioning.md`）。

- 产物：已登记号段 + 目标版本号 + CHANGELOG 新条目（首句完整，作为 tag 消息）。
- 验收：号段表「最新已用 / 下一可用」与 `git tag -l "<前缀>*" --sort=v:refname | tail -1` 一致；号未占用；CHANGELOG 条目已写且首句不以冒号收尾。

### Step 2 — 多 Agent 场景先占号

若并行开发，先 `scripts/version-claim.sh claim vX.Y.Z --topic "..."`；占号只改版本登记表一个文件，**不碰工作区、不切分支**。占不到就换号或等对方落地。

- 产物：远端版本登记表的占号提交。
- 验收：`next` 显示的下一个可用号不是你刚占的；worktree 场景按 `references/versioning.md` 的顺序操作。

### Step 3 — 预演发版

`scripts/release.sh vX.Y.Z --dry-run`：确认 tag 号、消息来源、指向提交、远端状态。

- 产物：预演输出（不写盘）。
- 验收：0 错误；tag 指向正确的提交；消息取自 CHANGELOG 正确条目。

### Step 4 — 执行发版（可重跑）

`scripts/release.sh vX.Y.Z` → `scripts/push-main.sh`（两步分开，各自幂等）。人工确认话术必须精确：`确认部署 prod vX.Y.Z`。

- 产物：annotated tag + 远端 tag + 远端分支更新。
- 验收：本地 tag、远程 tag、`origin/main` 三者指向同一提交。

### Step 5 — 出错时决策回滚 or 前滚

按 `references/rollback.md` 的判断树：数据安全问题优先回滚，已扩散的修复优先前滚热修。回滚也走 Step 1–4 发新版本，不删旧 tag。

- 产物：回滚决策记录 + 新版本（或热修 tag）。
- 验收：事故时间线、根因、action item 已登记。

## Bundled Resources

- `references/versioning.md` — 版本号语义、**号段启用即须登记（含断档与一提交双号的判据）**、CAS 抢占原理、worktree 局限、并发实践（端口/测试库/CI concurrency）。
- `references/rollback.md` — 回滚 vs 前滚判断树、回滚执行步骤、事故记录模板引用。
- `references/canary.md` — 灰度放量阶梯、熔断信号、观察窗口。
- `assets/CHANGELOG-条目.tpl` — 发版事件记录模板（标题、变更、影响、验证、回滚点）。
- `scripts/release.sh` — 幂等打 tag + 推送骨架（支持 `--dry-run` / `--at` / `--no-push`）。
- `scripts/push-main.sh` — 发版后补推分支骨架（幂等、不 force push、分叉保护）。
- `scripts/version-claim.sh` — 版本号抢占骨架（远端 refs 当锁，`claim` / `next` / `land`）。

## 边界

**能做**：版本号决策、幂等发版脚本、多 Agent 占号、回滚决策、灰度策略、变更记录模板。
**不能做**：定义工序门禁与"谁确认"（归 `eng-workflow`）、直接部署到生产环境、绕过人工确认自动发布。

> 本 skill 的脚本是**可移植骨架**，落地到具体项目需按该项目的 remote / 分支名 / tag 前缀定制；占位符与参数说明见各脚本头部。
