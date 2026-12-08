# 变更记录（release-ops skill）

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.0.1] - 2026-12-08

- **命中触发场景必须先加载本 skill**：frontmatter `description` 追加「命中上述触发词必须先加载本 skill」，Workflow 开头补一条执行提醒，避免只知道触发词、却没把 skill 加载进会话就凭经验开工。
- 随包安装分发：用户级与项目级副本都能看到这条规则；不改 skill 的边界与方法论。

## [1.0.0] - 2026-12-06

首个版本。从 `yunbian` 仓库 `release.sh` / `push-main.sh` / `version-claim.sh` 的真实踩坑抽取：

- 方法论：版本语义与 CAS 抢占（`versioning.md`）、回滚 vs 前滚判断树（`rollback.md`）、灰度放量（`canary.md`）。
- 产物：幂等发版脚本骨架、补推分支骨架、版本号抢占骨架、变更单模板。
- 边界：与 `eng-doc-system` 只通过 `WORKFLOW.md` 引用挂钩，不复制其门禁与落点规则。
