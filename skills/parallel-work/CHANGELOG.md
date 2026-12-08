# Changelog

All notable changes to `parallel-work` are documented here. Format follows Keep a Changelog.

## [1.0.1] - 2026-12-08

- **命中触发场景必须先加载本 skill**：frontmatter `description` 追加「命中上述触发词必须先加载本 skill」，Workflow 开头补一条执行提醒，避免只知道触发词、却没把 skill 加载进会话就凭经验开工。
- 随包安装分发：用户级与项目级副本都能看到这条规则；不改 skill 的边界与方法论。

## [1.0.0] - 2026-12-07

### Added

- 初始版本：多分支 / 并行会话 worktree 规范。
- `references/branch-lifecycle.md`：分支命名、基线、同步、合并与删除判据。
- `references/worktree-guide.md`：隔离边界、目录约定、环境补齐与反模式。
- `references/coordination.md`：任务台账、会话交接、与版本号抢占的关系。
- `assets/session-handoff.md.tpl`：会话交接块模板。
- `scripts/task-worktree.sh`：`new` / `list` / `status` / `close` 四个子命令，幂等且拒绝关闭脏工作区。
- `scripts/test-task-worktree.sh`：临时 bare 仓库端到端自测。
