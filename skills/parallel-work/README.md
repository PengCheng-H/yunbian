# parallel-work（多任务管理师）

**多任务管理师** · 几个任务同时开工，各占一份代码副本、各占一个端口，谁也不踩谁；AI 会话断了能接上，交出去的是干净收口。

## 解决什么

一个仓库同时跑多个任务时，最容易出事的不是写代码，而是**工作区互相踩、分支说不清归属、会话断了接不上**。

本 skill 管「任务怎么各占一个空间、怎么收口」。

## 什么时候用

- 同一仓库要同时做两个以上任务，且不想让未提交改动互相看见
- 「开个分支 / 独立 worktree / 多会话并行 / 别互相踩 / 任务做完怎么收」
- 需要把任务、分支、worktree 路径、PR 对上号，或接手中断的会话
- 会话结束前要留交接信息，让下一个会话知道在哪个目录继续

**不适用**：单人单任务顺序小改；单纯发版抢号（走 `release-ops`）；定义工序门禁（走 `eng-workflow`）。

## 给什么

| 内容 | 落点 | 作用 |
|---|---|---|
| worktree 与分支规范 | `references/worktree-guide.md` | 一任务一分支一工作区，建与删的动作 |
| 资源隔离 | `references/resource-isolation.md` | 端口、测试库等本地资源的分配与冲突避免 |
| 台账与交接 | `references/coordination.md（台账与交接）+ references/branch-lifecycle.md（分支生命周期）` | 任务↔分支↔路径↔PR 对照、会话交接 |

## 上手

先装：

```bash
/plugin install parallel-work --marketplace PengCheng-H/yunbian   # Claude Code，一行装完
npx skills add PengCheng-H/yunbian
./scripts/install.sh parallel-work --host workbuddy
```

再给任务开独立工作区：

```bash
git worktree add ../myproject-task-b ../main -b feat/task-b
cd ../myproject-task-b     # 任务 B 的独立空间
```

## 三条最容易忽略的

- **认清隔离边界**：worktree 隔离工作区与索引；`refs`、tag、stash 是**共享的**。它解决「改文件互相踩」，**不解决「抢同一个号」**——所以它替代不了 `release-ops` 的占号。
- **分支必须短命**：从最新基线创建，合并后删除；worktree 干净才关闭。
- **只提交自己改的路径**：多任务共用一个工作区时，`git add -A` 会把别人的改动一起带走。

## 边界

**能做**：任务空间开辟与收口、worktree 管理、本地资源隔离、会话交接台账。

**不能做**：版本号抢占（归 `release-ops` 的 `version-claim.sh`）、工序门禁与人工确认（归 `eng-workflow`）。

## 许可

MIT，见仓库根 [LICENSE](../../LICENSE)。