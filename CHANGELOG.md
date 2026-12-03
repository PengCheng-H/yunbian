# 仓库变更记录

记录本仓库的结构性变更与 skill 收录/版本变化。各 skill 的细节变更见其自身 `CHANGELOG.md`。

## [repo-v1.1.11] - 2026-12-03

### 修复
- **CI 工作流自己跑不起来**：`repo-v1.1.10` 推送后 verify run 立即 failure，`jobs` 数为 0——YAML 解析失败，连 job 都没生成。原因是 `run: |` 块里的 Python heredoc **顶格写**（缩进与 `run:` 齐平），YAML 把它当成顶层键。三处 heredoc 体与三个 `PY` 结束符全部补上块内缩进后恢复正常（本地用 pyyaml 解析 + 逐段执行验证通过）。
- **`set -e` 下的 `$?` 陷阱**：防护步骤写了 `python3 ...; [ $? -eq 2 ] || ...`，命令非零时 `set -e` 当场退出，`$?` 永远执行不到，表现为"脚本静默 exit 2"。改为 `set +e` → 存 `rc` → `set -e` 再断言。

### 新增
- CI 新增「工作流自身可解析」步骤：`pip install pyyaml` 后解析本工作流并断言有 `jobs` 与 `steps`。**反向验证过**：用顶格 heredoc 的坏文件跑，精确报 `ScannerError` 并 exit 1，提示直指"heredoc 缩进顶格"。

### 说明
- 教训：改工作流必须本地先解析一次。此前 `verify.sh` 只检查 `scripts/*.sh` 与 skill 内脚本语法，**不覆盖 CI 工作流自身**——这类错误 commit 阶段完全无感，只有推上去才炸。

## [repo-v1.1.10] - 2026-12-03

### 修复
- **init 危险路径防护（eng-doc-system 1.7.1，PATCH）**：实测 `init` 收到空字符串时，`Path("").resolve()` 返回调用者当前目录——合法目录，所有检查放行，**16 个骨架文件写进了本仓库根目录**（逐个核对 `git ls-tree` 后精确删除已复原）。同类 `.`、`~/`、`/` 都可大面积误写。
  - 现拒绝：空/`.`/`./`、家目录、文件系统根、eng-doc-system 自身仓库；均 exit 2 并说明原因。
  - 顺序：`--audit` 在防护之前放行（只读，且接入存量项目时目标就是仓库根；顺序写反过，把 `--audit` 误挡了）。
  - 不给 `--force` 例外，避免"覆盖已存在文件"这个开关兼任"我确定要写坏系统"。
- CI 新增「init 危险路径防护」步骤（六种路径 exit 2、audit 可用、不落盘）。

### 说明
- `eng-doc-system` **1.7.0 → 1.7.1**，三处版本同步。

## [repo-v1.1.9] - 2026-12-03

> 本条未单独打 tag，内容已并入 `[repo-v1.1.10]`（同一提交 `a4d036e`）。见 `[repo-v1.1.7]` 的说明。

### 新增
- **骨架版本台账（eng-doc-system 1.7.0，MINOR）**：`init` 生成的 `docs/` 与 `AGENTS.md` 此前没有任何版本标记，skill 升级后 agent 只能看出"skill 副本旧了"，答不出"这个项目的文档骨架过不过时"。补 `docs/.doc-system.json` 记录生成时的 skill 版本、模式、时间与全量历史。
  - 语义：`--force` 才更新 `version`；增量补齐保留原版本只追加历史，不谎报升级。
  - `verify_doc_system.py` 新增 `check_manifest()`：骨架落后给警告 + 变更级别，缺台账给警告，JSON 损坏才报错。

### 说明
- 台账用 JSON 放在 `docs/` 下、不进任何索引，避免自己变成孤儿或断链（已实测 full/lite 均不产生新警告）。
- 老项目首次 `verify` 会多出一条"缺台账"警告，属预期。
- `eng-doc-system` **1.6.0 → 1.7.0**，三处版本同步；CI 增加台账验证步骤。

## [repo-v1.1.8] - 2026-12-03

> 本条未单独打 tag，内容已并入 `[repo-v1.1.10]`（同一提交 `a4d036e`）。见 `[repo-v1.1.7]` 的说明。

### 新增
- **版本自检（eng-doc-system 1.6.0，MINOR）**：`install.sh` 是 rsync 一次性复制，副本装完即与仓库脱钩；skill 加载只读本地文本、不联网、不比版本。实测本机副本停在 1.2.0——缺 1.3.0/1.4.0/1.5.0 三层能力，无人察觉。
  - `scripts/install.sh`：装完写 `.install.json`（skill / version / commit / remote / repo / installed_at），rsync 加 `--exclude` 保护元数据。
  - `skills/eng-doc-system/scripts/skill_selfcheck.sh`：比对**上游**而非本地 HEAD，落后给版本对比 + 变更级别 + 更新命令（退出码 10）；24h 缓存、离线降级、`--force` 穿透。
  - `SKILL.md`「版本自检」小节 + `Bundled Resources` 补条目：会话内首次使用前跑一次，落后只提示不阻塞，**明确绝不自动更新**。

### 修复
- 自检首版的假通过：拿副本 commit 比本地 clone 的 HEAD，用户 clone 后长期不 pull 时本地 HEAD 自己就是旧的。构造实测（上游 1.2.0、用户库未 pull）首版输出「1.0.0 已是最新 exit 0」。改为读 `origin/<默认分支>`，并按分支名 fetch——`git fetch origin HEAD` 只写 FETCH_HEAD 不更新引用，这一步也踩了一次。
- 24h 缓存吞掉未处理的更新：查到 1.2.0 后副本未升，24h 内重跑静默退出。改为「上次结果仍高于副本则继续提示」。
- 副本版本以 `VERSION` 文件为准，元数据只作回退：文件是真相，手工替换副本时元数据会滞后。

### 变更
- `scripts/verify.sh` 新增「版本自检脚本」7 条行为契约断言，纳入 CI。
- 远程查询通道取舍：实测 `raw.githubusercontent.com` 与 `cdn.jsdelivr.net` 在本机网络下 SSL 握手失败，故走 GitHub API / 本地 git；CI 不联网也能测（用本地 bare 仓库）。

### 说明
- 仅仓库层与 skill 层变更，`eng-doc-system` **1.5.0 → 1.6.0**，三处版本同步。
- 本机副本已更新到 1.6.0；旧副本备份 `/tmp/eng-doc-system-1.2.0-backup-114131.tgz`。

## [repo-v1.1.7] - 2026-12-03

> **tag 序列说明**：`repo-v1.1.7` / `v1.1.8` / `v1.1.9` 三个条目**从未创建对应的 tag**。当时连续三次改动都攒在工作区未提交，最后一次性提交为 `a4d036e` 并直接打了 `repo-v1.1.10`。三者内容全部包含在 `repo-v1.1.10` 里（`git ls-remote --tags` 可确认远端确实没有这三个 tag，不是本地视图缺失）。本条目保留只作变更追溯，不补标——补标会让三个 tag 指向同一提交，反而把 tag 序列搞得更乱。`release.sh` 的 `derive_msg()` 只认 `^[-*] ` 开头的行，本节新增的是 `>` 引用行，故首条 bullet 仍为原本那条，不影响任何消息派生。

### 修复
- **`release.sh` 自动提取的 tag 消息会断在半句上**：`derive_msg()` 只取该节第一条目的一行，若这条以冒号收尾、真正内容全在缩进子项里，消息就停在冒号处。回补 `repo-v1.1.4` 时实际产出是"……两次打 tag 都出现「已存在」，排查结论："，只能改用 `-m` 手写。
  - 修法：首句以 `：`/`:` 收尾时，向下拼接最浅一层的子项，最多两条、总长超 240 字符则不再追加；无子项时原样保留。
  - 首句不以冒号收尾的条目（v1.1.0/1/3/5/6）行为不变。

### 变更
- `scripts/test-release.sh`：新增第 11 组场景（冒号结尾补子项 / 无子项原样保留），断言 28 → 34。用旧实现跑该组会精确红在「断在冒号」「没拼子项」两条，其余保持绿。
- `README.md`（发版小节）、`AGENTS.md`（§4 命令注释）补充消息提取规则。

### 说明
- 仅仓库层变更，未触碰 `skills/`，`eng-doc-system` 仍为 **1.5.0**。
- 已发布的 `repo-v1.1.4` tag（`d030c6e`）消息是手写的，内容正确，不回改。

## [repo-v1.1.6] - 2026-12-03

### 新增
- **存量项目接入层（eng-doc-system 1.5.0，MINOR）**：此前 skill 对"已有代码 + 已有文档"的老项目只有一句"勘察技术栈与现有 docs"，实测 `init` 后旧索引仍指向旧内容、旧笔记成孤儿，而 `verify` 报"骨架完整 16/16、退出码 0"——结构性通过掩盖了内容未接入。
  - `references/adoption.md`：接入工序 A1 摸底 → A2 盘点 → A3 判废（人确认）→ A4 反推 → A5 校准；判废四选项与判据、代码反推五张来源表、业务流程三角对照、七条反例。
  - `assets/doc-kit/adoption/00-接入盘点.md.tpl`：六节台账（概况 / 既有文档盘点 / 代码反推 / 三角对照 / 判废决议留痕 / 校准结果）。
  - `scripts/init_doc_system.py --audit`：只读摸底，输出盘点草稿，不写任何文件。
  - `scripts/verify_doc_system.py`：孤儿文档检测（`docs/` 下未被索引链接的 `.md`）+ 接入盘点表结构校验。
  - `assets/doc-kit/audit/README.md.tpl`：审查目录索引（原先 `00-审查基线.md` 无人索引）。

### 修复
- 索引模板未链子文件：`design/README`（01/05）、`architecture/README`（01 与 ADR 示例）、`help/README`（intro/appendix）、`versions/README`（两个 vX.Y.Z 模板）。此前均为行内代码而非链接，在线站点不可点击，且**新生成的骨架自己就带 8 个孤儿文档**。
- `init_doc_system.py` 抽出 `dst_rel_for()`，生成与摸底共用同一路径映射。
- `verify_doc_system.py` 的接入表「待定」检测改为只认表格单元格，避免正文措辞误报。

### 变更
- 文档体系 **13 类 → 14 类**（新增接入盘点）；`WORKFLOW.md` 总览加前置节点 `A1–A5` 与「前置工序：存量项目接入」小节，S0–S10 不变。
- **已有文档树会新出现孤儿警告**（退出码仍 0）：旧版模板生成的索引不链子文件。修法是把对应索引行改成链接。
- 仓库 `README.md`（版本表 + 新增第四类问题）、`AGENTS.md`（当前版本 + 索引必须链子文件的约定）、两份使用指南同步。

## [repo-v1.1.5] - 2026-12-03

### 新增
- **视觉方案能力（eng-doc-system 1.4.0，MINOR）**：补齐"要求按视觉规范审查、却从未定义规范"的空白，同时覆盖**产品界面**与**文档/图表**两类对象。
  - `references/visual-spec.md`：规定层方法论——令牌三层与取值、组件九态矩阵、图表选型与硬约束、无障碍硬指标、四断点退化、九条验收清单、七条反例。
  - `assets/doc-kit/design/05-视觉方案.md.tpl`：实现层模板，八节骨架 + 三张必须填满的表（令牌 / 状态 / 图表）。
  - `audit/00-审查基线.md.tpl`：D5 从一行占位展开为 9 条可勾选检查项。
  - `verify_doc_system.py`：05 存在时校验八节结构（缺失只警告，不破坏老文档树）。

### 变更
- `WORKFLOW.md.tpl`：S3 动作/产物、G3 四项检查、阶段表与 Mermaid 标签、S7 视觉验收、DoD 同步清单接入视觉方案（full/lite 各给可执行落点）。
- `design/README.md.tpl`、`references/doc-templates.md`、`references/doc-system-map.md`：清单、标准篇目编号、目录树与单一真源矩阵同步。
- `init_doc_system.py`：`LITE_SKIP` / `LITE_SKIP_OUTPUTS` / `LITE_NOTE` 加入 `design/05-视觉方案.md`。
- 仓库 `README.md`（版本表 + 新增第三类问题）、`AGENTS.md`（当前版本）。

### 说明
- 兼容性：full 模式新增 05 一份文件，其余 4 份文档的差异全为新增行/句子增补，无删减；lite 产物不生成 05，视觉约定改写进专题方案。
- CI 无需新增步骤：full / lite 双跑已覆盖（full 断言 16/16，lite 14/14）。

## [repo-v1.1.4] - 2026-12-03

### 修复
- **手写 `git tag -a … && git push` 会被重复执行，撞 `already exists` 中断整条链**。`repo-v1.1.1`、`repo-v1.1.3` 两次打 tag 都出现「已存在」，排查结论：
  - 排除项：无 `.git/hooks`（除 `*.sample`）、无 `core.hooksPath`、无 `alias.tag`、无 shell 层 `git` 包装函数。
  - 证据：两次报错的调用分别耗时 469s / 208s，而 tag 对象的 `tagger` 时间戳（`1796262082` / `1796263677`）正好落在对应调用的起始时刻——说明 tag 是**该次调用自己建的**，随后同一条命令又被执行了一次，第二次立即撞上已存在并返回 128。
  - 后果不只是报错：`&&` 链在 `git tag` 处断开，后面的 `git push origin <tag>` 根本没跑，tag 只留在本地。

### 新增
- `scripts/release.sh`：幂等的打 tag + 推送。把「建 tag」与「推 tag」拆成可独立重入的两步，任一失败重跑即收敛：
  - 本地已存在且指向同一提交 → 跳过创建，继续推送；远程也同步则直接 0 退出。
  - 本地已存在但指向别的提交 → 报错退出，**绝不移动**已有 tag。
  - 远程已有同名 tag 指向别的提交 → 报错退出，**绝不强推**。
  - 远程已有同提交、仅 tag 对象字节不同（消息差异）→ 保留远程版本，按已同步处理。
  - 消息默认取自 `CHANGELOG.md` 对应 `[repo-vX.Y.Z]` 条目（标题只有日期时取该节第一条）。
  - `GIT_SSH_COMMAND` 设 `ConnectTimeout=15` / `ServerAliveInterval`，避免 push 挂死拖住整条命令。
  - 退出码：`0` 成功（含"无需操作"）／`1` 状态冲突／`2` 参数错误。
- `scripts/test-release.sh`：10 组场景回归（首次创建、重复执行、本地指向冲突、远程指向冲突、`--dry-run`、参数校验、`--no-push`、本地 tag 被删后重入、同提交不同消息、`--at`），全程本地 bare 仓库，不访问网络。
- CI（`verify.yml`）新增「打 tag 脚本回归」步骤，双平台跑。

### 变更
- `AGENTS.md`：§0 边界表改为「用 `./scripts/release.sh`」；§4 补命令；§5 第 5 步明确不要手写 `git tag -a`；§7 反例新增一行。
- `README.md`：`scripts/` 目录树补两个脚本；CI 步骤表补一行；新增「发版（打 tag）」小节说明各场景行为与退出码。

### 说明
- 本次只有仓库层（脚本/文档/CI）变更，未触碰 `skills/`，`eng-doc-system` 仍为 **1.3.0**。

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
