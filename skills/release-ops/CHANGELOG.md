# 变更记录（release-ops skill）

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.0.0] - 2026-12-06

首个版本。从 `yunbian` 仓库 `release.sh` / `push-main.sh` / `version-claim.sh` 的真实踩坑抽取：

- 方法论：版本语义与 CAS 抢占（`versioning.md`）、回滚 vs 前滚判断树（`rollback.md`）、灰度放量（`canary.md`）。
- 产物：幂等发版脚本骨架、补推分支骨架、版本号抢占骨架、变更单模板。
- 边界：与 `eng-doc-system` 只通过 `WORKFLOW.md` 引用挂钩，不复制其门禁与落点规则。
