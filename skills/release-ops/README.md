# release-ops（发版管理师）

**发版管理师** · 把「发一次版」从一串手写 git 命令，变成**可重复执行、有人仲裁、能回滚**的工程动作。重跑不报 `already exists`，两个 AI 同时发版不抢号。

## 解决什么

发版的典型事故不是「不会打 tag」，而是：重跑报 `already exists` 没人知道能不能重试、两个会话抢同一个版本号、tag 推了分支忘了推导致 `origin/main` 落后、发错了只能 force push。

## 什么时候用

- 「发版 / 打 tag / 推个版本 / 这次该升到 vX.Y.Z」
- 多个会话或 Agent 并行开发，担心抢同一个版本号或 tag
- 发版脚本重复执行报 `already exists`，或推送中途失败不知能否重跑
- 线上出问题，要决策「回滚还是前滚热修」
- 需要灰度放量、变更单、发版检查清单

## 给什么

| 内容 | 落点 | 作用 |
|---|---|---|
| 幂等发版流程 | `references/versioning.md` | 版本号语义、CAS 抢占原理、打 tag 与推分支的顺序 |
| 版本号抢占 | `scripts/version-claim.sh` | 用远端 refs 当分布式锁（CAS），`claim` / `next` / `land` |
| 号段与登记 | `references/versioning.md` | 号段启用即须登记、编号断档是信号不是错误 |
| 回滚与灰度 | `references/rollback.md` + `references/canary.md` | 回滚决策、前滚热修、金丝雀放量 |
| 发版记录模板 | `assets/CHANGELOG-条目.tpl` | 标题、变更、影响、验证、回滚点 |

## 上手

先装：

```bash
/plugin install release-ops --marketplace PengCheng-H/yunbian   # Claude Code，一行装完
npx skills add PengCheng-H/yunbian
./scripts/install.sh release-ops --host workbuddy
```

再发版：

```bash
./scripts/release.sh repo-vX.Y.Z --dry-run   # 先看计划
./scripts/release.sh repo-vX.Y.Z             # 打 tag + 推 tag
./scripts/push-main.sh                       # 推分支（release.sh 不推分支）
```

## 六条核心主张

1. **幂等优先**：同一条命令跑一次和跑两次收敛到同一结果；任何一步失败，重跑即可。
2. **绝不移动已存在的 tag**：tag 一旦 push 就是别人的；本地/远程已有但指向不同提交，一律报错退出，不 `--force`。
3. **先占号再动工**：版本号是全局唯一资源，用共享远端的 non-fast-forward 当分布式锁。worktree 不隔离 `refs`，不能替代占号。
4. **号段本身就是资源**：新开一条号段必须登记——未登记的号段没有防撞号作用，只是看起来有。**一个提交只打一条号段的 tag**。
5. **tag 与分支分开推**：漏推分支会导致 `origin/main` 落后于 tag（出处仓库真实踩过 repo-v1.1.17）。
6. **回滚也是一次发版**：不删 tag、不改历史，而是发一个新版本把状态移回去，并保留事故记录。

## 边界

**能做**：发版流程、幂等脚本、版本号抢占、号段治理、回滚与灰度决策。

**不能做**：信息该放哪、工序走到哪步才发、谁确认（归 `eng-workflow`）；分支拓扑该怎么建（归 `env-promotion`）。

## 许可

MIT，见仓库根 [LICENSE](../../LICENSE)。