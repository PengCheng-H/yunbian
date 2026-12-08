# 变更记录（code-review skill）

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.0.1] - 2026-12-08

- **命中触发场景必须先加载本 skill**：frontmatter `description` 追加「命中上述触发词必须先加载本 skill」，Workflow 开头补一条执行提醒，避免只知道触发词、却没把 skill 加载进会话就凭经验开工。
- 随包安装分发：用户级与项目级副本都能看到这条规则；不改 skill 的边界与方法论。

## [1.0.0] - 2026-12-06

首个版本。补 `eng-doc-system` 门禁体系中"有人确认但没有怎么审"的缺口：

- 方法论：改动分级与审查深度（`review-levels.md`）、四层审查触角（`checklist.md`）、留痕与门禁联动（`traceability.md`）。
- 产物：审查记录模板、G3/G7 门禁意见模板。
- 边界：与 `eng-doc-system` 只通过 `WORKFLOW.md` 引用挂钩；单版本审查不替代 S10-R 跨版本审查。
