# 版本目录与版本号方案

> 所有版本归档索引。已实现：[implemented/](./implemented/) ｜ 规划：[planned/](./planned/) ｜ 历史：[archive/](./archive/)
> 模板文件：[implemented/vX.Y.Z-主题.md](./implemented/vX.Y.Z-主题.md) ｜ [planned/vX.Y.Z-主题.md](./planned/vX.Y.Z-主题.md)（复制改名后使用）
> **版本号注册（抢占制）**：[registry.md](./registry.md) — 动工前必须先在那里拿号，已用号永久不复用。

## 〇、版本信息分工（单一真源）

| 信息类型 | 唯一真源 | 读者 | 说明 |
|---|---|---|---|
| 版本号规则 / tag | 本文件 §一 + AGENTS.md §8 | 全员 | 编号、tag、`docs-` 独立号段 |
| 版本号占用 | [registry.md](./registry.md) | 全员/AI | **唯一仲裁点**：谁占号、什么状态、对应哪次提交 |
| 已实现时间线 | 本文件 §二 | 全员/AI | 一行一版本：日期 + 版本号 + 主题 |
| 规划路线与状态 | 本文件 §三 + design 路线图 | 产品/研发 | — |
| 实现细节 | implemented/ 一版本一文件 | 研发 | 取舍、改动、验证 |
| 变更明细 | changelog.md（最近 40 版） | 研发/客户 | Keep a Changelog |
| 历史变更 | archive/（按月） | 追溯 | 只归档 |
{{#full}}| 发布记录 | cicd/04-发布记录.md | 运维/审计 | 每次上线留痕 |{{/full}}
| 阻塞清单 | ../blockers.md | 全员 | 唯一权威 |
| 当前状态 | ../context.md | AI/新人 | 只写"现在是什么样" |

**维护规则**
1. 同一信息不得多处复制；重复以本表为准，其余改链接。
2. changelog 超 40 版按月归档。
3. **先占号再动工**：检查点在 S5 计划拆解之前——跑 `./scripts/version-claim.sh claim vX.Y.Z --topic "…"`，把号登记进 [registry.md](./registry.md) 并推到远端。占号是 CAS，撞号会被明确拒绝，不会出现两人拿到同一个号。
4. 版本落地：implemented/ 补文件 → §二 加一行 → changelog 加一条 → **commit** → `land` 登记 → 打 tag。land 必须排在 commit 之后、tag 之前——它记的是当前 HEAD，顺序反了会记成改动之前的提交。
5. 在线展示：版本中心构建期读取本目录静态渲染，不在线编辑、不动态生成，避免双真源。
{{#full}}6. 帮助同步：用户可见变更须同步 help/；帮助讲"怎么用"，版本中心讲"改了什么"。{{/full}}{{#lite}}6. 用户可见变更须在项目内嵌帮助/说明文档同步用法（`docs/help/` 为 lite 未生成，按需自建）；版本中心讲"改了什么"。{{/lite}}

## 一、版本号方案

- `v1.<大功能>.<patch>`：大功能加中间位；patch 每次独立改动递增。
- 纯文档改动：`docs-vX.Y.Z`，独立号段。两个号段**各自计数**，`v1.2.3` 与 `docs-v1.2.3` 可并存——所以注册表的「版本」列只写裸号 `vX.Y.Z`，`docs-` 前缀由「号段」列表达。
- 用过版本号永久不复用——**包括弃号的**（`aborted` 状态也不回收，否则历史记录会指向两次不同内容）。

**多会话 / 多 Agent 并行时如何不抢同一个号**：

tag 是全局唯一的，但"该用哪个号"是各会话独立判断的。两个会话各自决定 `v1.2.3`，第二个必然撞——而撞的时候代码已写完、文档已归档，返工最贵。所以**占号提前到动工之前**，并把占用推到共享远端作为仲裁：

```bash
./scripts/version-claim.sh claim v1.2.3 --topic "本次主题"   # 动手前第一件事
./scripts/version-claim.sh next                              # 只想看下一个可用号
./scripts/version-claim.sh claim v1.2.3 --if-free --topic "…" # 被占就自动顺延
```

> **worktree 不能替代占号**：它只隔离工作区与索引，`refs` 是共享的（同一个 `.git`）。实测在 A worktree 建 tag，B worktree 立刻可见并报 `already exists`。worktree 解决"改文件互相踩"，解决不了"抢同一个版本号"。

## 二、已实现版本时间线（按日期倒序）

### YYYY-MM-DD

| 版本 | 主题 |
|------|------|
| <!-- TODO: [vX.Y.Z](./implemented/vX.Y.Z-主题.md) --> | — |

## 三、规划版本状态索引

| 版本 | 主题 | 状态 |
|------|------|------|
| <!-- TODO: vX.Y.Z --> | — | 规划中 |
