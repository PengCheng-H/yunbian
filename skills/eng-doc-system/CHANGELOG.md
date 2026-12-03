# 变更记录（eng-doc-system skill）

本文件记录 skill 自身的演进。项目侧的文档变更记录在各项目的 `CHANGELOG.md` / `docs/changelog.md`。

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.3.0] - 2026-12-03

### 新增
- **模板条件块** `{{#full}}…{{/full}}` / `{{#lite}}…{{/lite}}`：模板可在一份文件里同时给出两种模式的表述，由 `init_doc_system.py` 的 `apply_mode()` 在生成时裁掉不匹配分支。
  - 整行只含一个条件块时，不匹配则**整行删除（含换行）**——表格行用这种写法，不会留空行把表切断。
  - 行内条件块只替换片段，用于句子/单元格内的小差异。
  - 跨行未闭合、或处理后仍有残留标记，直接报错（`exit 2`），不静默漏渲染。
- `references/doc-templates.md`：新增「模板语法」章节，写明两种标记、三条硬规则、何时该用条件块，以及改模板后的双模式实测要求。

### 变更
- **lite 变体不再只是"删链接"，而是给出可执行的替代落点**：
  - `WORKFLOW.md.tpl`：Mermaid 图的 S3/S7/S9/经验回流标签、阶段表 S3/S7/S9 行、S3 动作（ADR 改写入 `01-系统架构.md` 决策小节）、S7 动作与产物、热修②定位（根因改写入 `changelog.md` 事故条目）、S9 帮助手册条目与产物、S10 经验回流（三处→两处）、DoD 表的 `/help` 行、执行守则第 7 条。
  - `README.md.tpl`：目录↔工序表的 S3/S7/S9/S10 行、文档导航表的 `audit/ config/ help/` 行、维护铁律第 3 条。
  - `_root/AGENTS.md.tpl`、`versions/README.md.tpl`、`architecture/README.md.tpl`、`context.md.tpl`、`cicd/README.md.tpl`：指向 lite 未生成目录的表格行 / 说明句改用条件块。
- `init_doc_system.py`：`LITE_NOTE` 措辞由"条目已降级为纯文本"改为与条件块并存的说明；`degrade_lite_links()` 保留为兜底（防止新模板漏用条件块时又冒出死链）。

### 说明
- 兼容性：不带条件块的模板行为不变；**full 模式产物与 1.2.1 逐字节一致**（已用 `git archive` 取旧版脚本对比验证）。
- 条件块语法是新增约定，1.2.x 的模板仍可正常使用；升级不改变已生成项目的任何文件。

## [1.2.1] - 2026-12-03

### 修复
- **`--mode lite` 产物必然无法通过自家验收**：`init_doc_system.py` 在 lite 下跳过 `config/`、`help/`、`audit/`、`architecture/adr/`、`cicd/04-发布记录.md`，而 `verify_doc_system.py` 的 `REQUIRED` 仍把这些列为必备，实测报「14/16 必备文件 + 4 处断链」。现从两端一并修正：
  - `scripts/verify_doc_system.py`：新增 `--mode full|lite`（默认 `full`）；lite 下 `config/`、`help/` 的 README 不计入必备，输出标注当前模式。验收口径与"实际要求生成的内容"对齐。
  - `scripts/init_doc_system.py`：新增 `degrade_lite_links()`——lite 生成时把指向未生成产物的相对链接降级为纯文本（保留标签文字，不删行），并在 `docs/README.md` 首个标题后插入 lite 说明；消除"生成即死链"。表格结构、工序映射表保持完整可读。
- `SKILL.md`：修正 Step 3 命令参数名笔误 `--project-name` → `--name`（脚本实际只接受 `--name`）；Step 6 验收命令补 `--mode`。

### 说明
- lite 产物中 `WORKFLOW.md` 仍有纯文本形式的 `docs/audit/` 等表述（S7 产物落点），属流程指引而非链接，不构成断链；目录在首次使用时按需创建，README 顶部的 lite 说明已提示这些目录未生成。
- 兼容性：`--mode` 为可选参数，默认行为与 1.2.0 一致；full 模式产物逐字节不变，已安装副本可直接覆盖升级。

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
