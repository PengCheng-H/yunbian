# 仓库变更记录

记录本仓库的结构性变更与 skill 收录/版本变化。各 skill 的细节变更见其自身 `CHANGELOG.md`。

## [repo-v1.1.3] - 2026-12-03

### 新增
- 收录 `eng-doc-system` **1.3.0**（MINOR）：模板条件块 `{{#full}}…{{/full}}` / `{{#lite}}…{{/lite}}`，一份模板同时给出两种模式的表述，生成时按 `--mode` 裁剪。

### 变更
- **lite 产物从"删链接"升级为"给替代落点"**：`WORKFLOW.md`、`README.md`、`AGENTS.md`、`versions/README.md`、`architecture/README.md`、`context.md`、`cicd/README.md` 中凡指名 `audit/`、`help/`、`config/`、`architecture/adr/`、`cicd/04-发布记录.md` 的句子/表格行/Mermaid 标签，均改用条件块；lite 下给出可执行落点（如 ADR 写进 `01-系统架构.md` 决策小节、热修根因写进 `changelog.md` 事故条目）。
- `init_doc_system.py`：新增 `apply_mode()`（整行条件块丢弃时连换行去掉；跨行未闭合直接报错）、`LITE_NOTE` 措辞更新；`degrade_lite_links()` 降为兜底。
- `references/doc-templates.md`：新增「模板语法」章节（两种标记、三条硬规则、何时用、验收要求）。
- 文档同步：`README.md`（版本表 1.3.0）、`AGENTS.md`（当前版本 + §3.2 模板条件块约定与双模式验收）。

### 说明
- 兼容性：`full` 模式产物与 `repo-v1.1.2` **逐字节一致**（已用 `git archive` 取旧脚本对比验证）；不带条件块的模板行为不变。
- CI 无需改动：full / lite 两条端到端步骤已覆盖新机制。

## [repo-v1.1.2] - 2026-12-03

### 修复
- **`--mode lite` 产物必然验收失败**（`repo-v1.1.1` 登记的已知问题）：`init_doc_system.py` 在 lite 下跳过 `config/`、`help/`、`audit/`、`architecture/adr/`、`cicd/04-发布记录.md`，而 `verify_doc_system.py` 仍将其列为必备，实测报「14/16 必备文件 + 4 处断链」。两端一并修正，详见 `skills/eng-doc-system/CHANGELOG.md` [1.2.1]：
  - `verify_doc_system.py` 新增 `--mode full|lite`，lite 下 `config/`、`help/` 不再计入必备。
  - `init_doc_system.py` 在 lite 生成时把指向未生成产物的相对链接降级为纯文本，并在 `docs/README.md` 顶部插入 lite 说明，消除"生成即死链"。
- `SKILL.md`：修正 `--project-name` → `--name` 笔误（脚本不接受前者）。

### 变更
- 收录 `eng-doc-system` **1.2.1**（PATCH，默认行为不变，可直接覆盖升级）：`VERSION` / `SKILL.md` frontmatter / skill `CHANGELOG.md` 三处同步。
- CI 恢复 lite 门禁：`verify.yml` 的端到端步骤拆为 full / lite 两条，lite 以 `--mode lite` 验收。
- 文档同步：`README.md`（版本表、CI 门禁表、删除"已知缺口"改为模式一致性提示）、`AGENTS.md`（当前版本、端到端命令补 lite）、`docs/使用指南-AI.md` 与 `docs/使用指南-人.md`（验收口径随模式）。

### 说明
- 仅仓库层与 skill 脚本层改动，未改任何 `.tpl` 模板；full 模式产物逐字节不变。
- lite 产物中 `WORKFLOW.md` 仍以纯文本提到 `docs/audit/` 等落点，属流程指引（非链接），README 顶部说明已提示这些目录未生成、按需自建。

## [repo-v1.1.1] - 2026-12-03

### 新增
- **CI 门禁** `.github/workflows/verify.yml`：推送 `main`、打 `repo-v*` tag、提交 PR 或手动触发时运行，`ubuntu-latest` 与 `macos-latest` 双跑（覆盖 bash 3.2 与 5.x）。
  - 步骤：仓库脚本语法（`bash -n scripts/*.sh`）→ skill 包自检（`./scripts/verify.sh`）→ 端到端生成验证（`init_doc_system.py` 生成到临时目录后跑 `verify_doc_system.py`）。
  - `concurrency` 按 ref 分组并取消旧运行；`permissions: contents: read` 最小权限。
- `README.md`：新增徽章（verify 状态 / 最新 `repo-v*` tag / Python 版本）、「CI 门禁」小节、目录树补 `.github/workflows/`。
- `AGENTS.md`：常用命令补充 CI 触发条件与本地对应命令。

### 已知问题（`repo-v1.1.2` 已修复）
- `init_doc_system.py --mode lite` 与 `verify_doc_system.py` 的必备清单不一致：lite 跳过 `config/`、`help/`、`audit/`，而校验脚本仍将其列为必备，实测 lite 产物为「14/16 必备文件 + 4 处断链」，必然失败。
  - 当时未纳入 CI；修法见 `repo-v1.1.2`（校验脚本加 `--mode`，初始化脚本在 lite 下降级死链）。

### 说明
- 仅仓库层变更，未改动 `skills/eng-doc-system/` 下任何文件；skill 版本仍为 1.2.0，已安装副本无需重装。

## [repo-v1.1.0] - 2026-12-03

### 变更
- 仓库定名 **芸编**（目录 `HeSu/skills` → `HeSu/yunbian`）。
  - 取古人以芸香辟书蠹、书卷雅称「芸编」之意，喻本库为可复用技艺与法度的藏卷之所。
  - 同步更新 `README.md`（标题、释义、目录树根名）、`AGENTS.md`（标题与仓库概述）、`docs/使用指南-人.md`（两处绝对路径）。
  - 仅改名，未动 skill 目录名、`SKILL.md` 的 `name` 字段与已安装副本，**无兼容性影响**。

### 说明
- 因 `SKILL.md` 的 `name` 与内容未变，已安装的 `eng-doc-system` 无需重装。
- 本地 git 远端地址需按新仓库名调整（首次 push 时设置）。

## [repo-v1.0.0] - 2026-12-02

### 新增
- 仓库初始化：`skills/`（多 skill 存放）、`docs/`（使用与规范）、`scripts/`（安装与自检）。
- 收录 `eng-doc-system` **1.2.0**：工程文档体系 + 人机协同交付流水线。
  - 13 类文档（含 `WORKFLOW.md` 工序地图）
  - 42 份可生成模板（doc-kit），含新增 `WORKFLOW.md.tpl` 与 PRD 02/03/09
  - 5 份 references（新增 `pipeline.md` 运行期工序方法论）
  - 3 个脚本（初始化 / 校验 / 飞书同步）
- 文档：
  - `README.md` — 仓库总览与三分钟上手
  - `AGENTS.md` — 本仓库 AI 协作规则（边界 / 约定 / 反例）
  - `docs/使用指南-人.md` — 安装、初始化、按工序跑需求、升级卸载、FAQ
  - `docs/使用指南-AI.md` — 加载时机、三段式执行、边界、自检清单
  - `docs/新增-skill-规范.md` — 多 skill 扩展的目录/命名/版本/验收标准
- 脚本：`scripts/install.sh`（用户级/项目级安装）、`scripts/verify.sh`（包自检）。

### 说明
- 本仓库为**新建**，无历史版本。后续 skill 升级用 MINOR/PATCH，仓库结构变更用 MAJOR。
