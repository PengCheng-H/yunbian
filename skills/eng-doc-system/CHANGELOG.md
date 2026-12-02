# 变更记录（eng-doc-system skill）

本文件记录 skill 自身的演进。项目侧的文档变更记录在各项目的 `CHANGELOG.md` / `docs/changelog.md`。

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.2.0] - 2026-12-02

### 新增
- `references/pipeline.md`：**运行期工序编排方法论**——S0–S10 + S6.5 总表、四道人门禁 + CI 机器门禁、门禁留痕、DoR/DoD、热修旁路、双闭环、需求追踪 ID、6 个按项目定制字段、常见反模式、落地检查清单。
- `VERSION` 与 `CHANGELOG.md`：skill 自身版本化。

### 变更
- `SKILL.md`：frontmatter 增加 `version: 1.2.0`；新增"运行期工序（装好之后每个诉求怎么跑）"章节；Bundled Resources 收录 `pipeline.md`。
- `scripts/verify_doc_system.py`：`REQUIRED` 增加 `docs/WORKFLOW.md`；新增工序结构检查（S0–S10 / S6.5 / 四道人门禁 / CI / 留痕 / 热修 / DoD / Mermaid）、`docs/README.md` 的目录↔工序映射检查；断链检查从"仅 `./` 开头"扩展为**全部相对链接**（跳过 `versions/archive` 历史快照与构建目录）；补充 `{{占位符}}` 残留统计。
- `assets/bootstrap-prompt.md`：文档清单补 `docs/WORKFLOW.md` 并顺延编号（17 项）；硬性规则补 S6.5 提交工序、门禁留痕、异常路径三条；精简版提示词同步。

## [1.1.0] - 2026-12-02

### 新增
- `assets/doc-kit/WORKFLOW.md.tpl`：人机协同流水线模板（11 阶段 + S6.5、四道人门禁 + CI、热修旁路、双闭环），保留分支/tag/远端 `<!-- TODO -->`。
- `assets/doc-kit/README.md.tpl`：增加 WORKFLOW 索引与"目录 ↔ 工序对应"表。

### 变更
- `SKILL.md`：文档体系由 12 类扩为 13 类（新增 WORKFLOW.md 工序地图）；Step 3 说明生成 WORKFLOW.md；Step 5 索引要求补工序地图与映射表。
- `references/doc-templates.md`：新增"〇、人机协同流水线"规范节（五节结构 + 四条设计铁律 + 项目化 TODO）。
- `references/doc-system-map.md`：目录树与职责边界表纳入 WORKFLOW.md（13 类）。

## [1.0.0] - 2026-12-01

### 新增
- 初版：`SKILL.md`、5 份 references（doc-system-map / agent-rules / doc-templates / online-reading / knowledge-base）、38 份 doc-kit 模板、3 个脚本（init / sync_feishu / verify）、`bootstrap-prompt.md`。
- 覆盖：AGENTS.md 边界、PRD、Design、架构 + ADR、测试 + 审计、note/blockers、版本中心、CI/CD、配置清单、帮助手册、在线阅读、知识库单向同步。
