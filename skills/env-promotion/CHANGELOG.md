# 变更记录（env-promotion skill）

本文件记录 skill 自身的演进。项目侧的环境与分支变更记录在各项目的 `docs/WORKFLOW.md` / `DEPLOYMENT.md`。

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.0.3] - 2026-12-14

### Changed

- **展示名从「环境提升线路」改为「部署管理师」，tagline 同步重写。** 上一版（1.1.1 及之前）的展示名直接把内部术语搬上了货架：「幂等」「基线」「并行」「总纲」「线路」这些词，我因为读过 SKILL.md 所以一眼就懂，但**用户没读过，看到只会懵**。用户原话是「文档体检是啥意思，不能是产品文档管理师之类的？」——问题成立。
- **新口径**：名字里必须有**用户日常会说的动作词**（管理 / 部署 / 检查 / 审查），后面跟角色词；七个 skill 成一套，而不是七个互不相干的条目。tagline 改为**用户的原话痛点**，不堆术语。
- 展示名与 tagline 的单一真源仍在 `SKILL.md` 的 `metadata`（`display_name_zh` / `display_name_en` / `tagline_zh` / `tagline_en`），`marketplace.json` 的 `displayName` 由门禁断言与之一致。上架 WorkBuddy / 腾讯 SkillHub 时照抄。
- README 标题同步改为 `# env-promotion（部署管理师）`。

## [1.0.2] - 2026-12-14

### Changed

- **加展示名字段（`metadata.display_name_zh` / `display_name_en` / `tagline_zh` / `tagline_en`），作为各市场上架时的单一真源。** 背景：Agent Skills 开放标准里没有 `display_name`，`name` 又强制 ASCII kebab-case，所以中文展示名不可能靠 `name` 实现，只能按渠道分头处理。本 skill 的展示名定为「环境提升线路」，按 121 条 WorkBuddy 市场条目实测的高安装量规律取的（对象+动作、4–6 字、不带品牌前缀、无重名）。上架 WorkBuddy / 腾讯 SkillHub 时直接抄这些值，不要另起名字。
- README 标题加中文名（`# env-promotion（环境提升线路）`），并在「上手」节补一行市场安装命令——纯英文标题与缺失的安装行都会降低转化。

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