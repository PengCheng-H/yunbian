---
name: parallel-work
description: 多分支与并行会话工作区规范：为同一仓库的多个任务建立独立分支与 git worktree，覆盖分支命名、任务↔分支↔worktree 台账、端口与本地资源隔离、tag 落点校验、同步合并、会话交接与清理。触发：多分支、开分支、并行开发、多个 AI 会话、独立 worktree、工作区隔离、任务分支、worktree 清理、分支冲突、端口占用、端口冲突、tag 不在主线。命中上述触发词必须先加载本 skill，不得只凭项目规则摘要或既有经验跳过。
metadata:
  version: 1.1.2
  agent_created: true
  # 展示名真源，见 code-review/SKILL.md 里的长注释（各平台从哪读的不一样）。
  display_name_zh: 多任务管理师
  display_name_en: Parallel Task Manager
  tagline_zh: 几个任务同时开工，各占一份代码和端口，谁也不踩谁，会话断了能接上
  tagline_en: One worktree per task, no port collisions, resumable after a break
---

# 多任务管理师（Parallel Task Manager）

## Overview

一个仓库同时跑多个任务时，最容易出事的不是写代码，而是**工作区互相踩、分支说不清归属、会话断了接不上**。本 skill 把“一个任务 = 一条短命分支 + 一个独立 worktree + 一条本地台账”变成可执行动作。

理论底座：`git worktree` 的隔离边界、短生命周期分支、显式路径提交、任务状态可恢复。

**边界先行**：本 skill 只管“任务怎么各占一个空间、怎么收口”。版本号抢占归 `release-ops` 的 `version-claim.sh`；工序门禁与人工确认归 `eng-workflow`。worktree 不隔离 `refs`，因此**本 skill 不替代占号**。

## When to Use

- 同一仓库要同时做两个以上任务，且不想让未提交改动互相看见。
- 用户说“开个分支 / 独立 worktree / 多会话并行 / 别互相踩 / 任务做完怎么收”。
- 需要把任务、分支、worktree 路径、PR 对上号，或接手中断的会话。
- 会话结束前要留交接信息，让下一个会话知道在哪个目录继续。

不适用：单人单任务顺序小改；单纯发版抢号（走 `release-ops`）；定义工序门禁（走 `eng-workflow`）。

## Core Principles

1. **一任务一分支一工作区**：不共用分支，不在同一工作区切来切去。
2. **认清隔离边界**：worktree 隔离工作区与索引；`refs`、tag、stash 共享。它解决“改文件互相踩”，不解决“抢同一个号”。
3. **分支短命**：从最新基线创建，合并后删除；worktree 干净才关闭。
4. **显式路径提交**：永远不用 `git add -A`，只加自己改的路径。
5. **台账只有一份**：`.git/parallel-work/<task>.env` 是本地唯一真源，不复制进 `docs/`；跨人协作靠 issue / PR。
6. **环境自带，端口自占**：worktree 不检出被忽略的 `.env`、依赖、本地数据库；建完先按 `.env.example` 补齐，再跑测试。端口、测试库、缓存目录**按 task-id 隔离并从环境变量下发**，不要改源码里的端口常量——并行时每个会话都会改同一行，合并必冲突。

## 资源总览

| 产物 | 落点 | 作用 |
|------|------|------|
| 工作区脚本 | `scripts/task-worktree.sh` | 建 / 列 / 查 / 关任务分支与 worktree，幂等且不清空脏工作区 |
| 脚本自测 | `scripts/test-task-worktree.sh` | 临时 bare 仓库跑通新建、幂等、脏工作区拒绝、关闭 |
| 分支策略 | `references/branch-lifecycle.md` | 命名、基线、同步、合并、保护与删除判据；**tag 必须落在主线祖先上的判据** |
| 资源隔离 | `references/resource-isolation.md` | 端口分配、配置被上游覆盖的修法、测试库与缓存隔离、启动自检 |
| worktree 指南 | `references/worktree-guide.md` | 隔离边界、目录约定、环境补齐、反模式 |
| 协作与交接 | `references/coordination.md` | 台账、端口分配依据、会话交接、与占号的关系、冲突处理 |
| 交接模板 | `assets/session-handoff.md.tpl` | 会话结束时留下的可粘贴交接块 |

## Workflow

> **先加载再动手**：命中「When to Use」的场景时必须先把本 skill 加载进会话，不得只凭项目规则摘要或既有经验跳过。

### Step 1 — 判定要不要独立空间

- 两个任务会同时改同一批文件，或你需要在两个会话间保留互不相干的中间态 → 开独立 worktree。
- 只是顺序做一件小事 → 不必开，省下环境补齐成本。
- 产物：一句话任务主题 + 稳定 `task-id`（小写字母/数字/连字符）。
- 验收：`task-id` 能一眼对应 issue 或待办，不重复。

### Step 2 — 若涉及发版，先按发版 skill 占号

顺序固定：**远端占号 → 开 worktree 施工 → 在 worktree 里 land / commit / tag**。占号命令与规则见 `release-ops`，本 skill 不复制。不涉及发号的任务可跳过此步。

- 产物：已占到的版本号（或明确“本次不需要”）。
- 验收：不会在 worktree 里发现 tag 已被别人建走。

### Step 3 — 开分支与 worktree

```bash
./scripts/task-worktree.sh new <task-id> --topic "任务主题" [--base main]
```

- 产物：分支 `task/<task-id>`、目录 `../<repo>-task-<task-id>`、`.git/parallel-work/<task-id>.env` 台账。
- 验收：`new` 再跑一次不报错、不覆盖；`list` 能看到这一行。

### Step 4 — 补齐环境并占用端口

```bash
lsof -nP -iTCP:"${PORT:-5173}" -sTCP:LISTEN    # 占用则先看清是谁，不要直接 kill
```

- 按 `.env.example` 补 `.env`，装依赖，测试库/schema 按 task-id 独立。
- 端口由 `task-id` 推出固定偏移，走环境变量；**改配置项后要逐场景实测**（缺省 / 指定 / 被占用顺延），只测缺省等于没测——缺省值与硬编码值相同时两种实现看起来一模一样。
- 产物：可用环境 + 实际监听端口。
- 验收：断言"实际端口 == 期望端口"，不是"进程起来了"。详见 `references/resource-isolation.md`。

### Step 5 — 在施工目录里工作

```bash
cd ../<repo>-task-<task-id>
cp -n .env.example .env          # 按需补齐被忽略的本地环境
# 只提交自己改的路径
git add <自己的路径> && git commit -m "..."
```

- 产物：独立工作区里的改动与提交。
- 验收：`status <task-id>` 显示的未提交路径都是本任务的；没有 `git add -A`。

### Step 6 — 同步与交接

```bash
./scripts/task-worktree.sh status <task-id>   # 看 ahead/behind 与脏文件
```

- 产物：合并/PR 前的状态判断；中断时把 `assets/session-handoff.md.tpl` 填好留给下个会话。
- 验收：交接块写清分支名、worktree 路径、基线、未提交改动与下一步。

### Step 7 — 收口

```bash
./scripts/task-worktree.sh close <task-id>   # 干净才移除 worktree，保留分支
```

- 产物：worktree 已移除、台账标记 `closed`；分支是否删除由"是否已并入基线"决定。
- 验收：`list` 不再显示活跃空间；未并入的分支仍可找回，没有被静默删除。
- 本任务打过 tag 的，收口前先验它在主线内：`git merge-base --is-ancestor <tag>^{} main`（前置：非浅克隆）。

## Bundled Resources

- `references/branch-lifecycle.md` — 分支命名、基线、同步、合并、保护与删除判据；含「tag 必须落在主线祖先」的三条拓扑命令与「等价」必须写成「代码逐字节相同」的判据。
- `references/resource-isolation.md` — 端口按 task-id 分配、配置项被上游钩子覆盖时的 `enforce:'post'` 修法、测试库/缓存隔离、启动前占用自检。
- `references/worktree-guide.md` — 隔离边界、目录约定、环境补齐、常见反模式。
- `references/coordination.md` — 台账、端口分配依据、会话交接、与占号的关系、冲突处理。
- `assets/session-handoff.md.tpl` — 会话交接块模板。
- `scripts/task-worktree.sh` — `new` / `list` / `status` / `close`，幂等、拒绝脏关闭。
- `scripts/test-task-worktree.sh` — 临时仓库端到端自测。

## 边界

**能做**：任务分支与 worktree 的创建/发现/状态/清理；会话交接；并行冲突的预防规则。

**不能做**：抢版本号或打 tag（归 `release-ops`）；定义工序门禁与人工确认（归 `eng-workflow`）；自动合并或 force push；替你处理未提交改动。

> 脚本是可移植骨架：分支前缀、目录位置可用 `--prefix` / `--dir` 调整；台账存在 `.git/parallel-work/`，仅本地，不跨机器同步。
