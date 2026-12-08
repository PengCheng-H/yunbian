# 变更记录（env-promotion skill）

本文件记录 skill 自身的演进。项目侧的环境与分支变更记录在各项目的 `docs/WORKFLOW.md` / `DEPLOYMENT.md`。

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.0.1] - 2026-12-08

- **命中触发场景必须先加载本 skill**：frontmatter `description` 追加「命中上述触发词必须先加载本 skill」，Workflow 开头补一条执行提醒，避免只知道触发词、却没把 skill 加载进会话就凭经验开工。
- 随包安装分发：用户级与项目级副本都能看到这条规则；不改 skill 的边界与方法论。

## [1.0.0] - 2026-12-07

### 新增：环境提升线路规范

- 首版。把"代码从任务分支走到生产"抽象为**有方向、有准入、有回灌**的线路，补上此前只有零散 TODO 占位符的空白。
- `references/topology.md`：简化 GitFlow / trunk-based / 环境分支三条线路的拓扑、取舍与迁移判据，含"长命分支必须有回收判据"的理由。
- `references/promotion-gates.md`：把每条提升边（from → to）拆成准入条件、签核人、留痕落点；强调准入先于合并，禁止"先合再补测"。
- `references/backflow.md`：明确"提升单向、回灌显式"，给出 hotfix 回灌的触发条件、方向与顺序（先回灌再删分支）、冲突与漂移处理。
- `assets/promotion-record.md.tpl`：一次提升的可追溯记录（边、提交、门禁结论、签核）。
- `scripts/promotion.sh`：`check` / `map` / `record` 三个子命令，只读校验方向与合并状态，不执行 merge / push。
- `scripts/test-promotion.sh`：临时仓库端到端自测，覆盖方向拦截、未合并拦截、分支不存在。

### 边界

- 不抢版本号、不打 tag（`release-ops`）；不开任务分支 / worktree（`parallel-work`）；不定工序门禁与确认话术（`eng-doc-system`）。