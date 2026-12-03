# 变更记录（eng-doc-system skill）

本文件记录 skill 自身的演进。项目侧的文档变更记录在各项目的 `CHANGELOG.md` / `docs/changelog.md`。

遵循语义化版本：新增能力记 MINOR，修正/表述调整记 PATCH，破坏性结构调整记 MAJOR。

## [1.7.1] - 2026-12-03

**init 危险路径防护（PATCH）**。实际踩过一次：测试命令里临时目录变量未定义，`init` 收到空字符串，`Path("").resolve()` 得到调用者的当前目录——是合法目录，于是所有检查放行，**16 个骨架文件写进了本仓库根目录**。同类路径（`.`、`~/`、`/`）都能造成大面积误写。

### 修复

- `init_doc_system.py` 在写入前拒绝三类目标，一律 exit 2 并说明原因：
  - 空值 / `.` / `./`：会在调用者工作目录里生成骨架。
  - 家目录 / 文件系统根：几乎不可能是项目根，写了污染整台机器。
  - eng-doc-system 自身的仓库（存在 `skills/eng-doc-system/SKILL.md`）：模板源头不该再生成骨架。
- 防护顺序很关键：**`--audit` 必须排在写入防护之前放行**。摸底是只读操作，而接入存量项目时目标恰恰就是"某个项目的仓库根"——挡在前面会让 A1 摸底没法用。实测踩过一次顺序错误（`--audit` 被误挡）。
- 不给 `--force` 例外：`--force` 的语义是"覆盖已存在文件"，若同时兼任"我确定要写坏系统"，一次手滑就会不可挽回。

### 变更

- CI `verify.yml` 新增「init 危险路径防护」步骤：六种危险路径必须 exit 2、`--audit` 在仓库根必须可用、仓库不得多出骨架文件（用文件存在性判断，不用 `git status` 判空——PR 场景下工作区本来就可能有无关脏文件）。

## [1.7.0] - 2026-12-03

**骨架版本台账**。此前 `init` 生成的 `docs/` 与 `AGENTS.md` 里**没有任何版本标记**（grep 不到版本号），所以 skill 升级后 agent 只能判断"skill 副本旧了"，无法回答"这个项目的文档骨架过不过时、要不要迁移"——这正是"建议用户执行文档框架更新"缺的那块前置信息。

### 新增

- `docs/.doc-system.json`（生成物）— 骨架版本台账：`skill` / `project` / `version` / `mode` / `generated_at` / `history[]`。
  - `version` 表示"这套骨架当前所处的 skill 版本"。
  - `--force` 全量重生成 → 更新 `version` 与 `generated_at`。
  - 增量补齐（不加 `--force`、已有台账）→ **保留原 `version`**，只追加 `history` 条目（含 created / kept 计数），不谎报升级——因为此时是旧骨架混着新补的文件，本就处在中间态。
  - 每次生成都追加 `history`，note 区分「首次生成 / 增量补齐 / force 全量重生成」。
- `verify_doc_system.py` 新增 `check_manifest()`：
  - 台账版本 < 当前 skill 版本 → 警告并给出变更级别（PATCH/MINOR/MAJOR），提示对照 CHANGELOG 判断是否补齐新增模板；**迁移由人决定，脚本不改内容**。
  - 台账版本 > 当前 skill 版本 → 警告（可能用了更新版本的模板）。
  - 缺台账 → 警告（老项目本就没有，但这正是"看不出该不该迁移"的根因）。
  - 台账 JSON 损坏 → **错误**（exit 1，文件写坏是缺陷，与"历史遗留缺失"区分开）。
- CI `verify.yml` 新增「版本台账验证」步骤：断言首生 version 正确、增量重跑追加历史且不谎报版本、旧骨架能被 verify 识别。

### 变更

- `init_doc_system.py`：新增 `MANIFEST_REL` / `skill_version()` / `write_manifest()`；生成摘要多打一行 skill 版本与台账路径。
- `references/doc-system-map.md`：目录树补 `.doc-system.json`，单一真源矩阵补「骨架由哪一版 skill 生成 → `.doc-system.json`」。
- `SKILL.md` 文档体系总览补台账说明。

### 说明

- 台账是 **JSON 不是 Markdown**：它不需要人读，也不该进索引被链接（否则白送一个孤儿/断链），放在 `docs/` 下与 `.git` 同级即可被 `verify` 直接读取。
- 老项目升级后第一次 `verify` 会出现"缺台账"警告，属预期；补台账需重跑 `init`（`--force` 会覆盖已有内容，先备份）或手写一份。

## [1.6.0] - 2026-12-03

**版本自检层**。`install.sh` 是 rsync 一次性复制，副本装完即与仓库脱钩；skill 加载只读本地文本、不联网、不比版本。实测本机副本停在 **1.2.0**——落后 1.3.0（模板条件块）、1.4.0（视觉方案）、1.5.0（存量接入）三层能力，而没有任何人会察觉，旧 agent 一直按旧框架产出旧骨架。

### 新增

- `scripts/skill_selfcheck.sh` — 版本自检，退出码 0（最新/无法判断）/ 10（有更新）/ 2（参数错误）：
  - **比对对象是上游，不是本地 HEAD**。首版实现拿副本 commit 比本地 clone 的 HEAD，用户 clone 后长期不 pull 时本地 HEAD 自己就是旧的，实测得出"1.0.0 已是最新"的假通过而远端已是 1.2.0。现改为优先读本地仓库 `origin/<默认分支>`（按分支名 fetch；`fetch origin HEAD` 只写 FETCH_HEAD，不更新引用，踩过），失败再走 GitHub API（`releases/latest` → `contents/.../VERSION`）。
  - **不用 raw.githubusercontent.com / jsDelivr**：实测该网络环境下两者 SSL 握手失败（`SSL_ERROR_SYSCALL`），GitHub API 与 `git ls-remote` 正常。
  - **24 小时缓存**记在 `.install.json` 的 `last_checked_at` / `last_check_result`；但缓存**不允许吞掉尚未处理的更新**——上次已查到新版而副本未升时，继续提示（首版实现静默退出，用户会以为没事）。
  - **副本版本以 `VERSION` 文件为准**，元数据里的 `version` 只作回退：文件是真相，元数据可能因手工替换副本而滞后（踩过：改了 VERSION 但元数据仍是旧值，导致继续误报）。
  - 离线降级：`--offline` 且本地仓库有新版时仍判定落后并标注"未联网"；完全查不到时明说"无法判断"、退出 0，绝不假装通过。
  - 按语义化版本给出变更级别（PATCH / MINOR / MAJOR），MAJOR 额外提示先读 BREAKING 说明。
  - **只提示，不改任何文件。**
- `SKILL.md`「版本自检」小节 — 会话内首次使用前跑一次 `--quiet`；落后就转告用户并**继续用当前版本完成任务**；明确"绝不自动更新"及三条理由（副本不在 git 下无法回滚、覆盖本地定制、会话中途换规则导致前后产物矛盾）。

### 变更

- `scripts/install.sh`（仓库侧）：装完在目标目录写 `.install.json`（skill / version / commit / remote / repo / installed_at）；rsync 加 `--exclude='.install.json'`，避免更新时把元数据一并删掉。无 python3 时跳过写元数据并提示。
- `scripts/verify.sh`：新增「版本自检脚本」行为契约测试 7 条（缺元数据静默、落后报 10、提示含命令、提示含级别、缓存不吞更新、离线仍能判定、无仓库时明说无法判断）。

## [1.5.0] - 2026-12-03

**存量项目接入层**。此前 skill 对"已有代码 + 已有文档"的老项目只有一句"Step 1 勘察技术栈与现有 docs"，实测结果是：`init` 原地保留旧文档、并排生成新骨架，旧索引仍指向旧内容（双真源），旧笔记无人索引（孤儿），而 `verify` 报"骨架完整 16/16、退出码 0"——**结构性通过掩盖内容未接入**。

### 新增

- `references/adoption.md` — 接入工序方法论：A1 摸底 → A2 盘点 → A3 判废（人确认）→ A4 反推 → A5 校准；判废四选项（保留/合并/改写/废弃）及判据；代码反推五张来源表（模块/接口/数据模型/配置/业务流程）；业务流程三角对照（业务 → 文档 → 代码入口）；七条反例。
- `assets/doc-kit/adoption/00-接入盘点.md.tpl` — 接入台账模板（六节：概况 / 既有文档盘点 / 代码反推 / 三角对照 / 判废决议留痕 / 校准结果）。
- `scripts/init_doc_system.py --audit` — 只读摸底：扫描既有 md（首标题、行数、是否被索引引用）、代码模块、技术栈信号、CI 配置，输出盘点表草稿并区分三类需人决定事项（已改动冲突 / 孤儿 / 已生成未改动）。不写任何文件。
- `scripts/verify_doc_system.py`：
  - **孤儿文档检测**：`docs/` 下未被任何索引链接的 `.md` 报警告（链接指向目录时按 `dir/README.md` 计，与索引惯例一致）。
  - **接入盘点表校验**：存在则检查「去向」列、业务流程三角对照、确认人留痕，并对表格单元格内的「待定」告警。
- `assets/doc-kit/audit/README.md.tpl` — 审查目录索引（原先 `audit/00-审查基线.md` 无人索引，恒为孤儿）。

### 修复

- 索引模板未链到子文件：`design/README` 的 01/05、`architecture/README` 的 01 与 ADR 示例、`help/README` 的 intro/appendix、`versions/README` 的两个 vX.Y.Z 模板文件，此前均为行内代码而非链接——在线站点下不可点击，且新生成的骨架自己就有 8 个孤儿文档。现全部改为相对链接。
- `init_doc_system.py` 抽出 `dst_rel_for()`，生成与摸底共用同一套路径映射，避免两处规则漂移。

### 变更（兼容性）

- 文档体系由 13 类增至 **14 类**（新增接入盘点）。
- `WORKFLOW.md` 总览新增前置节点 `A1–A5`，正文新增「前置工序：存量项目接入」小节；新建项目跳过，S0–S10 不变。
- **已有文档树会新出现孤儿警告**：旧版模板生成的索引不链子文件，升级后 `verify` 会对这些文件报警告（退出码仍为 0）。修法是把对应索引行改成链接，属一次性编辑。
- 新增 7 处 `<!-- TODO -->`（来自接入盘点模板），`init` 后 TODO 总数由 66 升至 73。

### 验证

- `verify.sh` 0 错误；full 16/16、lite 14/14，断链 0、孤儿 0、残留条件块 0、表格连续性 ok。
- 反向测试：注入 `docs/stray-note.md` → 精确报孤儿；盘点表填「待定」→ 精确报出。
- 存量模拟（旧 README + 旧 PRD 索引 + 会话记录 + `src/`）：改前 `init` 后旧索引失联、`notes.md` 成孤儿且验收通过；改后 `--audit` 准确列出 4 份旧文档、1 个冲突、1 个孤儿。

## [1.4.0] - 2026-12-03

### 新增
- **视觉方案层（Visual Spec）**：补齐原先"要求按视觉规范审查、却从未定义规范"的空白。同时覆盖两类对象——**产品界面**（配色/字号/间距/组件状态/响应式/无障碍）与**文档与图表**（图表选型/坐标轴/数字格式/灰阶可辨/配图来源）。
  - `references/visual-spec.md`（规定层）：三条铁律（令牌只定义一次、视觉变更同 PR 同 tag、稿子不是真源）、令牌三层（primitive→semantic→component）与各档取值、组件九态矩阵、图表选型表与硬约束（≤5 系列、轴标单位、柱图零基准、禁 3D/双 Y 轴）、无障碍硬指标（4.5:1 / 3:1 / 44px / 焦点可见 / 动效 ≤200ms）、响应式四断点与表格退化规则、九条视觉验收清单、七条反例。含中文业务场景的语义色约定（涨红跌绿 + 必须叠符号）。
  - `assets/doc-kit/design/05-视觉方案.md.tpl`（实现层）：八节骨架 + 令牌表 / 状态矩阵 / 图表约束三张必须填满的表 + 可勾选验收清单。
- `audit/00-审查基线.md.tpl`：D5 由一行占位展开为 9 条可勾选检查项（令牌/状态/极端态/对比度/颜色之外/键盘/响应式/图表/暗色）。
- `verify_doc_system.py`：新增视觉方案检查——文件存在时校验八节结构，缺失时报 warn 而非 error（不破坏既有的老文档树）。

### 变更
- `WORKFLOW.md.tpl`：S3 动作/产物、G3 门禁四项检查、阶段表与 Mermaid 标签、S7 视觉验收、DoD 同步清单均接入视觉方案（full/lite 各给落点）。
- `design/README.md.tpl`：文档清单增 05 行（full 才出现），编写规范第 6 条与真源说明按模式分叉。
- `references/doc-templates.md`：新增「视觉方案」小节；标准篇目补 05 并顺延后续编号；模板语法节的 LITE_SKIP 清单同步。
- `references/doc-system-map.md`：目录树、13 类职责表、单一真源矩阵（新增"设计令牌""组件状态与图表规范"两行）。
- `init_doc_system.py`：`LITE_SKIP` / `LITE_SKIP_OUTPUTS` / `LITE_NOTE` 加入 `design/05-视觉方案.md`（lite 不生成，视觉约定写进专题方案）。

### 说明
- 兼容性：full 模式**新增** `docs/design/05-视觉方案.md`，并在 `WORKFLOW.md`（S3/G3/S7/DoD）、`design/README.md`、`audit/00-审查基线.md` 中**追加**视觉条目——既有章节与既有规则未删改（已用 `git archive` 取 1.3.0 脚本对比确认：4 个文件差异全为新增行或句子增补，无删减）。lite 产物不生成 05，视觉约定改写进专题方案。
- 版本三处同步：`VERSION` / `SKILL.md` frontmatter / 本文件。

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
