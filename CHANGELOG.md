# 仓库变更记录

记录本仓库的结构性变更与 skill 收录/版本变化。各 skill 的细节变更见其自身 `CHANGELOG.md`。

## [repo-v1.1.50] - 2026-12-14

- **7 个 skill 的展示名与 tagline 全部重写——上一版把内部术语直接搬上了货架。** 用户在 `repo-v1.1.49` 发布后追问「文档体检是啥意思，不能是产品文档管理师之类的？界面基线、多任务并行、上生产路线图是什么意思？」，并提出「多任务并行管理师」「生产部署地图」这类改法。**这个批评成立**：上一版名字之所以我不觉得有问题，恰恰因为我读过 SKILL.md，而用户没读过——「幂等」「基线」「并行」「总纲」「线路」对他是纯粹的陌生符号。**自己看得懂不是标准，用户看得懂才是。**

  | skill | v1.1.49（上版） | v1.1.50（本版） |
  |---|---|---|
  | code-review | 代码审查 | **代码审查官** |
  | doc-audit | 文档体检 | **文档管理师** |
  | eng-workflow | 研发流程总纲 | **研发流程管理师** |
  | env-promotion | 环境提升线路 | **部署管理师** |
  | parallel-work | 并行工作区 | **多任务管理师** |
  | release-ops | 幂等发版 | **发版管理师** |
  | ui-baseline | 界面基线 | **界面检查师** |

- **新口径**：名字里必须有**用户日常会说的动作词**（管理 / 部署 / 检查 / 审查），后面跟角色词；七个 skill 由此成一套，而不是七个互不相干的条目——**统一感本身就是"高级"的来源，不必靠生造词**。`tagline` 改为**用户的原话痛点**，不再堆术语，例如 `ui-baseline` 从「强制视口 + 截图与数值同源」改为「截的图其实是 500 宽裁成 390 的假图？统一视口截图，图上的数字和实际对得上」。
- **代价与抵消**：「管理师」「检查师」本身不是搜索词。但平台搜索同时匹配 `description_zh`，而 7 个 description 的中文触发词齐全（「文档审查」「断链检查」「环境提升」「代码怎么上生产」等），所以**名字承担吸引、description 承担被搜到**，分工明确。这也是 `repo-v1.1.49` 里那条「拟人后缀中位安装量 346 vs 功能型 1,010」的数据没有推翻本方案的原因——那条数据针对的是**只有拟人后缀、没有功能描述**的条目。
- **单一真源不变**：`SKILL.md` 的 `metadata`（4 个键）仍是真源，`marketplace.json` 的 `displayName` 由 `verify.sh` §5b 断言与之一致，`test-display-name.sh` 的 25 条断言原样通过（漂移/缺失四种注入仍全被捕获）。

## [repo-v1.1.49] - 2026-12-14

- **给 7 个 skill 定了「市场卡面大标题」（展示名），并把展示名做成单一真源 + 门禁。** 起因是用户问「上架各个平台时显示的国际化/本地化名称，怎么弄醒目、一点就通、容易吸引人点进来」。查证后发现一个必须先讲清的事实：**Agent Skills 开放标准里根本没有 `display_name` 字段**（只有 `name`/`description`/`license`/`compatibility`/`metadata`/`allowed-tools` 六个），而 `name` 受硬约束必须是 ASCII kebab-case——**中文展示名不可能靠 `name` 实现**（改了 Claude/Codex/Gemini/Cursor 全部拒绝加载）。所以展示名必须**按渠道分头处理，不存在一处写完全生效**：

  | 渠道 | 从哪读展示名 | 本仓库怎么管 |
  |---|---|---|
  | Claude 插件市场 | `marketplace.json` 的 `displayName`（官方字段，可含空格与中文，省略回退 `name`） | ✅ 已写，自动生效 |
  | WorkBuddy / 腾讯 SkillHub | 平台侧 `display_name_zh`/`display_name_en`（**不读 SKILL.md**） | 提交时手填，值从这里抄 |
  | skills.sh | 卡片标题**直接显示 `name`**，中文无效 | 只能靠 `description` 中文首句 |
  | 本地安装列表 | 读 `name`（实测本地副本无 `_meta.json`） | 同上 |

- **命名按 121 条 WorkBuddy 市场实测数据定的口径**：高安装量（>10000）的 65 条名字字符数**中位数 9、均值 9.2**，结构是**「对象 + 动作」**（`Excel 表格处理` 140 万、`PPT 演示文稿` 125 万、`Word 文档处理` 106 万），中文名**都不带品牌前缀**，括号补充仅 3 例。最终取 4–6 字的品类直白型，**7 个名字已核对 121 条现有条目无重名**：代码审查 / 文档体检 / 研发流程总纲 / 环境提升线路 / 并行工作区 / 幂等发版 / 界面基线。
- **单一真源：7 个 `SKILL.md` 的 `metadata` 加 `display_name_zh` / `display_name_en` / `tagline_zh` / `tagline_en`。** `metadata` 是标准明确允许的任意键值对，无副作用。以后上架任何平台照抄即可，不用重新起名，也不会出现「同一个 skill 在两个平台叫两个名字」。
- **`marketplace.json` 7 个条目加 `displayName`（中文）**，用官方 `claude plugin validate .` 实测 `✔ Validation passed`。**顺带修掉校验器给出的 6 条建议**：7 个 skill README 都缺「一行装我」的安装命令（`/plugin install <name> --marketplace PengCheng-H/yunbian`），已在「上手」节补齐；README 标题也从 `# code-review` 改为 `# code-review（代码审查）`——纯英文标题一眼看不出是干嘛的。
- **防退化：`verify.sh` §5b 新增「展示名同源」断言**（marketplace 的 `displayName` 必须与 `SKILL.md` 的 `display_name_zh` 逐字一致；缺任一侧都算错，缺了会静默回退成英文 `name`）。自带极简 frontmatter 读取，**不引入 PyYAML**——本仓库卖点是零第三方依赖，门禁自己更不能靠 `pip install`。
- **新增 `scripts/test-display-name.sh`（25 条断言），已接入 CI 与 `verify.sh`**：用临时假仓库注入四种缺陷（两处漂移 / 缺 `display_name_zh` / 缺 `display_name_en` / 缺 `displayName`），逐一确认断言点名报错，外加真仓库 7×2 的中英名齐全检查。**四种注入全部被捕获。**
- **写这个测试时踩到两个"抽段即失真"的坑，都值得记下来**：
  - **`fail()` 在 `verify.sh` 里只累加计数、不改退出码**（退出码由文件末尾统一按 `FAIL` 决定）。我抽段时只复刻了 `fail()` 而没复刻「累加一次」这层，于是四条注入变成**报了红却 `rc=0`**——假绿。修法是 runner 里 `fail()` 必须同时累加。
  - **抽段抽多了**：一开始整段抄 `# 5b.`，而后半截是 `pack-skill.sh` 的检查，它会**真的打一个 zip**，在假仓库上必然失败，于是 runner 恒 `rc=1`、正常态被判红。改为只锚 `echo "== 市场分发资产 =="` 到它对应 `if` 的闭合 `fi`。**抽段的结束锚点绝不能写死注释措辞**——上一轮 `test-tag-lineage.sh` 就是锚了 `# 5. 模板内部链接`，一改标题就抓到文件尾。

## [repo-v1.1.48] - 2026-12-14

- **`eng-doc-system` 改名 `eng-workflow`（skill 2.0.0，BREAKING），并把"总入口"的触发面收窄成路由层。** 起因是回答「skill 命名是否是中文语境下的检索条件、让人一眼知道干嘛」这个问题时发现：`name` 受开放标准硬约束必须是 ASCII kebab-case（`^[a-z0-9]+(-[a-z0-9]+)*$`），改成中文会让 Claude/Codex/Gemini/Cursor 全部拒绝加载——所以"一眼看懂"只能靠中文标题与 `description`，这一层本来就做到了。**真正的问题是名字的字面与实际职责错位**：`eng-doc-system` 字面是"工程文档系统"，实际却是仓库任何改动的流程总纲（S0–S10 工序、四道门禁、阶段技能路由、版本号抢占），文档体系只是其产物之一。用户说「加个接口」「把超时改成 30 秒」时，看名字绝不会想到它。
- **更严重的是它曾把专业 skill 全淹了。** 旧 `description` 写着「任何要改动仓库内容的诉求（哪怕一句话很普通）：加接口、加功能、调参数、加配置、升级依赖…」，本意是"别拿改动小当借口跳过流程"，实际效果却是抢掉所有人的触发。实测两例：「代码怎么上生产」同时命中本 skill 与 `env-promotion`；「升级依赖」只命中本 skill。宿主按 `description` 匹配，命中多个时行为由宿主决定——**专业 skill 永远抢不过写得最宽的那个**。
- **改法**：`description` 598 → 453 字符，删光所有具体改动词，改为路由口径（审代码走 code-review、发版走 release-ops、开分支走 parallel-work、环境提升走 env-promotion、查文档走 doc-audit；本 skill 只回答这一步该谁做/哪个阶段/过没过门禁）。`When to Use` 第二类整节重写，表前加**「路由先于总纲」**硬约束；判断口径拆成两句——**要不要走流程**（会写进仓库就必须走）＋**走流程由谁主导**（单一动作 → 专业 skill；跨边界/问工序/建体系 → 本 skill）。混成一句就变成"全归我"。
- **改名不能把老项目弄坏，三处做了新旧兼容**：① `managed-by` 标记写入用新名、**判定同时认新旧**（只认新名会让老项目重跑 `install-hooks.sh` 时把自家 hook 当别人的备份一份，看着像撞车）；② 「目标是本 skill 自身仓库」的防呆**新旧目录名都认**（该防呆的由来是"一次实测把 16 个文件写进本仓库根目录"，改名后只认新名会让它在旧克隆上失效，代价太高）；③ 台账 `skill` 字段新生成写新名，旧值不影响验收（`verify_doc_system.py` 只读 `version`）。`init_doc_system.py` 与 `install-hooks.sh.tpl` 都实测过：把 hook 标记改回旧名后重跑，**不产生多余备份**。
- **史实一律不动**：根 `CHANGELOG.md` 与各 skill `CHANGELOG.md` 的历史条目保留旧名（改了就是伪造记录）；只在必须说明来龙去脉的地方加"当时名为 eng-doc-system"。全仓 34 个文件、177 处引用已按"面向用户的改新名、史实与兼容代码留旧名"逐处处理，不是无脑 `sed`。
- **顺带确认命名清单**（其余 6 个均通过）：`code-review`/`doc-audit`/`env-promotion`/`parallel-work`/`release-ops`/`ui-baseline` 全部符合开放标准正则，且 `description` 均为中文、含用户原话触发词（"发版""开分支""PR 审查""文档是否过时"等）。`doc-audit` 经评估保留原名（`audit` 已足够准确，与 `code-review` 的区分靠 description 里的中文触发词）。

## [repo-v1.1.47] - 2026-12-14

- **把「别人能不能装上」做成可验证的资产**：marketplace 清单 + 7 个 skill 的 README/LICENSE + 打包脚本；并在做反向验证时挖出三处**门禁自身失效**一起修掉——其中最严重的一处是「模板内部链接」检查自 `repo-v1.1.29` 起从未真正执行过，却一直返回 0。
- **三类改动的共同点是同一个母题**：都在检查「文档里有没有写」，没人检查「事实上成不成立／别人能不能用」。规则存在 ≠ 事实成立，脚本存在 ≠ 它在跑。

### 一、分发资产（新增）

- **`.claude-plugin/marketplace.json`**：Claude 插件市场清单，7 个 skill 各自成条目（`source` 指向 `./skills/<name>`）。字段从各 `SKILL.md` 的 `description` 首句生成，避免手写漂移。**已做真实闭环验证**：`claude plugin validate .` → `✔ Validation passed`；`claude plugin marketplace add` → `✔ Successfully added`；`claude plugin install code-review@yunbian` → `✔ Successfully installed`、`Status: ✔ enabled`、`Read from: .../skills/code-review`。测试后完整清理（uninstall + marketplace remove，确认 0 残留）。
- **7 个 `skills/*/README.md`**：市场卡片正文的唯一来源（没有 README 用户点进去看到一片空白）。统一体例：解决什么 / 什么时候用 / 给什么（表格）/ 上手 / 核心主张 / 边界 / 许可。
- **7 个 `skills/*/LICENSE`**：从根 LICENSE 复制。**这是 `pack-skill.sh` 体检时发现才补的**——仓库根有 LICENSE 不等于分发包里有，zip 只打 skill 目录。缺了会被审核打回或产生授权歧义。
- **`scripts/pack-skill.sh`**：单 skill 打 zip（`<skill-name|all>`、`--out <目录>`、`--dry-run`）。与 `portable.sh` 分工写在头注释：前者是换形态让宿主读得懂，后者是换个信封让市场收得下。体检四件套 `SKILL.md README.md VERSION LICENSE` + `references/` 目录，并交叉校验 `VERSION` 与 `SKILL.md` frontmatter 的 `metadata.version` 必须一致。在 `$SKILLS_DIR` 下打包，让 zip 顶层是 `<skill>/` 而非散文件。

### 二、防退化门禁（新增断言）

- **`verify.sh` §1** 必需文件从 `SKILL.md VERSION CHANGELOG.md` 扩到含 `README.md`、`LICENSE`。
- **`verify.sh` §5「skill README 内部引用」**：查 README 里反引号包裹的 `references/x.md`、`assets/x.tpl`、`scripts/x.sh`（`./scripts/` 按仓库根解析）是否真的存在。**这条的直接动因是我写 7 个 README 时凭印象编了 5 个不存在的文件名**（`env-promotion/references/branch-topology.md` 实为 `topology.md`、`ui-baseline/references/capture.md` 实为 `capture-and-naming.md`、`parallel-work/references/worktree.md` 实为 `worktree-guide.md`、`release-ops/assets/version-claim.sh.tpl` 实为 `scripts/version-claim.sh`）。**新写的文件最需要机器核。** 修完后 28 处引用 0 断链。
- **`verify.sh` §5b「市场分发资产」**：校验 `marketplace.json` 必需字段、`plugins` 与 `skills/` 子目录**双向一一对应**、`source` 不含 `..`（Claude 校验器明确拒绝）且目录存在且有 `SKILL.md`；校验 `pack-skill.sh` 有可执行位、语法正确、**真打一个 zip 验证顶层为 `<skill>/` 且含三个文件**（只做 `bash -n` 抓不到"打包逻辑坏了但语法没问题"）。
- **新增 `scripts/test-pack-skill.sh`（25 条断言），已接入 CI 与 `verify.sh`**：覆盖参数防护 / zip 顶层形态（散文件会让市场解压出一堆垃圾）、必需文件是否真的在包里、体检拦截（缺 README 必须 rc=1 且不产出 zip）、版本号交叉校验、`all` 打包数量与 `skills/` 目录数一致、`--dry-run` 不落盘。**四类注入全部被捕获**：改坏 zip 结构（4 红）/ 体检漏 README（3 红）/ 去掉版本校验（2 红）/ usage 写死行号（1 红）。第四条一开始**没抓到**——原断言只验「有帮助文字」，而写死行号多打的源码里恰好也含「用法」二字，照样命中。补一条反向断言「帮助里不能出现 `set -`/`REPO_ROOT=`/`while ` 等源码特征」才抓住。**这正是本仓库反复出现的「只做正向断言 = 假绿」的又一例。**
- **写这个测试时又踩了三处老坑，都已修**（说明这类错误有很强的复现性，不是偶然）：
  - `pack-skill.sh` 的 `usage()` 用 `sed -n '2,30p'` 取头注释，而注释块实际到第 27 行——`set -uo pipefail`、`REPO_ROOT=...` 被当成帮助打印出来，用户看帮助看见半截脚本。改为 `awk` 取「第一个非注释行为止」，范围跟着注释块走而不是跟着行号走。
  - `pack-skill.sh` 的错误信息里 `$fver（升版漏改一处）`——**全角左括号被吞进变量名**，`set -u` 下报 `fver�: unbound variable`，真正的错误信息打不出来，用户只看到乱码。改为 `${fver}`。`verify.sh` 第 959 行 `（$m/$u）` 同病，一并改 `${m}/${u}`（实测输出变成 `full/` 后跟坏字节）。
  - `test-pack-skill.sh` 里 `"…（$EXPECT）"` **同一个坑第三遍**。本仓库已踩过 5 次，这是第 6、7、8 次——**规则写在文档里、人还是会犯，说明这条必须由门禁而不是自觉来兜**（`verify.sh` 已有「无全角标点吞变量名」的断言，但只覆盖 `scripts/test-*.sh` 里的特定模式，覆盖面不够）。
- **`--out ""` 会往文件系统根目录写**（本次实测发现）：空路径在 shell 里静默退化成「当前目录」，一路走到 `zip … /code-review-1.1.0.zip`，靠内核只读保护才没落地。补两道校验：`--out` 空值 rc=2、`--out /` rc=2。**空参数必须在动文件之前拦住，不能等 zip 报错后再归为「打包失败」**——前者是参数错误，后者会让人以为磁盘坏了。
- **`notexist` 时补列可用 skill**（原来只报「不存在」，用户得自己去 ls）。
- **反向验证六项全做**：删 `README.md` → §1 报缺；条目名改 `bogus` → 双向报「多出条目」+「未上架 skill」；`source` 含 `..` → 被拒；`source` 指不存在目录 → 报错；去掉可执行位 → 报错；删 README 让 zip 缺件 → 被 §5b 拦下。每项还原后回到 0 错 0 警。

### 三、修掉三处门禁自身失效（本轮实证挖出，均为历史遗留）

- **`verify.sh` 的「模板内部链接」检查自 `repo-v1.1.29` 起从未执行过（历经 17 个版本）。** 第 390 行长这样：`echo "== 模板内部链接 =="python3 - "$SKILLS_DIR" <<'PY'` —— **`echo` 后面缺换行**，`python3` 被当成 `echo` 的参数，heredoc 喂给了忽略 stdin 的 `echo`。整段 python 一句没跑，`LINK_RC` 拿到的是 `echo` 的成功码 0。**这是"命令压根没执行、门禁却返回绿"的最纯粹形态**：连假绿都不算，是"没跑但报通过"。补上换行后第一次真跑，恰好是全绿的——恰好，不是应该。
- **同一段还有第二层失效：`set -euo pipefail` 下 python 非零退出会当场掐断整个脚本。** 原写法 `PY` 换行后 `LINK_RC=$?`，`set -e` 先杀掉脚本，`LINK_RC` 根本来不及赋值、`FAIL` 不累加、**后面所有门禁（市场分发、版本自检、仓库视图）一条都不跑**。实测注入断链时脚本在第 142 行直接截断，日志只剩 145 行。改为 `python3 ... || LINK_RC=$?` 显式接住，再接 `if/else`（`set -e` 下 `[ ] && ` 条件为假也会中断，本仓库踩过）。修后注入断链：错误被点名、后续 197 项断言全部继续执行、累计 3 错、rc=1。
- **`§5b` 里我新写的 `_zip="$(ls "$_pk_tmp"/*.zip 2>/dev/null | head -1)"` 同样会掐断脚本。** `ls` 无匹配 rc=2，`pipefail` 让它穿透重定向，`set -e` 立即杀脚本——实测连下一行 `echo` 都不打印。**这是我自己在本次改动里引入的**，被"删 README 让 zip 缺件"这项反向验证抓到（现象是 §5b 第二条断言整行消失，不是报红）。补 `|| true`。
- **`§8` 的 README 文件数对账也有一颗同类的雷**：`claimed="$(grep -F "$row_pat" README.md | head -1 | ...)"`，`grep` 无匹配 rc=1 → 掐断脚本，**于是紧跟其后的那句 `fail "README 的文件数表里找不到…（表格格式变了？）"` 永远不会打印**。这条提示存在的唯一意义就是"表格格式变了"，而它恰恰在表格格式变了的时候打不出来。补 `|| true` 后实测：删掉表格里一行 → 正确报出「找不到 lite/no 这一行（表格格式变了？）」并跑完剩余门禁。
- **`test-tag-lineage.sh` 的段落抽取锚死了 §5 的注释措辞。** 抽取用 `sed -n '/^# 4e\./,/^# 5\. 模板内部链接/p'`，而本次把 §5 标题改成了「skill 级 README 里的内部引用必须存在」→ 结束锚点失配 → `sed` 一路抓到文件尾，把后面所有段的代码（上千行）混进 `sec4e.sh` 执行，**7 条断言集体错乱**。改为通用段标题匹配 `/^# 5[a-z]*\./`。鲁棒性实测：把 §5 标题换成任意措辞，回归仍 17/17。

### 教训（三条，都指向同一件事）

- **`echo "..."命令` 这种粘连没有任何工具会报错** —— bash 语法合法、`bash -n` 通过、退出码 0。本仓库已经因为"看起来在管其实没管"栽过多次（规则只 grep 文档、门禁修改了仓库自身、hook 读到上一次的消息），这次是同一个母题的最新一例：**能跑通不等于跑了**。凡新增一段 `python3 <<PY` 检查，必须做一次「注入缺陷 → 必须变红」的反向验证，否则无法区分"通过"与"没跑"。
- **`set -euo pipefail` 与 `$(...)` 的组合是静默杀手**：`grep` 无匹配（rc=1）、`ls` 无匹配（rc=2）、`find` 路径不存在（rc=1）——这些"正常的空结果"都会被 `pipefail` 升级成脚本级终止，且**现象是日志突然变短、后面的门禁消失**，极易被当成"跑完了、没问题"。文中三处雷全是这个形态。**凡是"预期可能为空"的命令替换，一律 `|| true`。**
- **回归测试自己也会脆**：抽取被测代码时锚定注释措辞，等于让"改文案"变成"测试失效"。锚点要锚结构（段标题编号），不要锚文案。

## [repo-v1.1.46] - 2026-12-14

- **v1.1.45 的 CI 跳过判据选错了：用 `$CI` 环境变量当判据，把 CI 里的回归测试本身也一起绕过了，双平台齐红。** 上一版为了修「tag 触发的 CI 误报」引入了 `if [ "$CI" = "true" ]; then skip`，结果 CI 里跑 `test-tag-lineage.sh` 时，脚本拉起的**临时仓库继承了 `CI=true`**，于是 `verify.sh` 在那里面也无条件跳过 —— 「该报的必须报」那一半断言（①a/①b/②a/③a/③b/③c/④a/⑥c）集体变红。**这是同一个 bug 换了一副面孔：跳过条件跟着环境变量走，而不是跟着判断的前提走。**
- **改为按前提判断：`HEAD` 是否附着在分支上。** 开发者仓库是 attached（`git symbolic-ref -q HEAD` 成功），CI 的一次性检出（tag / PR）是 detached（失败）—— 这才是真正的前提差异。实测两种状态都验过：模拟 tag 触发的 CI（detached + `origin/main` 停在上一版），§4e 正确跳过；回到 `main` 分支后，同一仓库仍正确报出漂移。
- **`test-tag-lineage.sh` ⑥ 组改为 detached 判据（3 条）**：detached 下跳过 / detached 下不报错 / **回到 main 后仍正确报错**。并做双跑验证：`CI=true ./scripts/test-tag-lineage.sh` 也必须 17/17（上一版正是在这个环境下炸的），现已通过。
- **两条教训**：① **判据要跟着前提走，不要跟着环境变量走** —— `$CI` 描述的是"在哪跑"，不是"能不能判"；② 修一个误报时，必须同时确认它不会把**另一侧的正当报警**一起关掉，否则就是把"误报"换成了"漏报"，而漏报更看不见。

## [repo-v1.1.45] - 2026-12-14

- **修掉 v1.1.44 刚发布就暴露的 CI 红灯：新加的 §4e 在 CI 里没有成立的前提。** 由 tag 触发的 CI 双平台（ubuntu + macos）齐红，报「1/44 个 tag 不在 origin/main 祖先链上：repo-v1.1.44」，而由 `main` 触发的那次通过。根因不是环境坏了，是**这条断言被放错了地方**：tag 触发的 job 检出的是**该 tag 的快照**，其中 `origin/main` 还停在「推送 tag 那一刻」的远端状态——`main` 的 push 还没被这个 job 看到，于是**刚打好的新 tag** 相对它成了"未来提交"，被判成漂移。而且即便 `actions/checkout` 不是浅克隆（实测 CI 里 `is-shallow=false`，所以它走进了严格分支），这个 job 里也只有一个快照，**无权判断「tag 有没有合回 main」——那需要看 main 的现在**。
- **修法：CI 环境一律跳过 §4e**，理由写成与浅克隆并列的两条。这条判断的正确产地是开发者的完整本地仓库，不是 CI 的单快照；CI 上的职责是跑 `test-tag-lineage.sh`（在临时仓库里造出完整拓扑来验断言本身），而不是拿自己的残缺视图去判真仓库。
- **这一条是我在 v1.1.44 里预判到一半、漏掉一半的地方**：当时已经想到「`release.sh` 打完 tag 但还没 `push-main.sh` 时本地会误报」并据此把基准改成「本地与远端取较新」，却没预判到 CI 里 tag 触发的那一半——那个 job 连"较新"都无从比较。教训是：**发版中间态有两个观察者（本地、CI），只修一边等于没修**。
- **`test-tag-lineage.sh` 补 ⑥ 组（3 条）**：CI 下必须跳过 / CI 下即使有游离 tag 也不报错 / **非 CI 时同一仓库仍正确报错**（证明"跳过只在 CI 生效"，不是把断言弄成永远不报）。反向验证：删掉 CI 跳过分支 → ⑥a/⑥b 立刻红，⑥c 保持绿，还原后 17/17。
- **AGENTS.md §3.5 同步补上「CI 上一律跳过」及两条理由**，避免后人把跳过当成"为了绿而跳过"而删掉。

## [repo-v1.1.44] - 2026-12-14

- **修掉一处「规则写在文档里、但没有机器在管」的缺口：tag 是否真的都在 main 上，此前没有任何检查。** 起因是上一轮讨论「要不要给芸编仓库自己装那套流程门禁 hook」。查了三条 hook 的每一条在本仓库的实际后果，结论是不该装：① 禁止直提 main 与本仓库 54 提交 / 0 merge / 1 作者的纯线性 trunk-based 形态直接冲突；② 「提交信息必须带 vX.Y.Z」在 54 个提交里只成立 19 个，其余是纯 fix/docs/chore 且由同一个 tag 覆盖；③ `pre-push` 要核对的 `docs/versions/registry.md` **在本仓库根本不存在**（它只是 `assets/doc-kit` 里的模板），装上会拦住每一次 tag 推送。三条同时装上，人会立刻开始绕过它，连提醒作用也失去。**但核查过程暴露了一处真问题**：`verify.sh` 的「分支线路定义」（§4c）只断言 **AGENTS.md 里写了 `trunk-based`/`squash`/`annotated` 三个词**——读的是文档不是仓库。tag 被挪到别的分支而文档一字未改时，门禁照样全绿，这正是「看到 tag 和 main 不在一条线上」长期无人察觉的原因。
- **新增 `verify.sh` §4e「tag 与 main 的祖先关系」**：逐个判断 `repo-v*` tag 是否为 `main` 的祖先，漂移的逐个点名并计为错误。三个实现决定都来自会误报的现实形态：
  - **浅克隆下跳过。** `merge-base --is-ancestor` 依赖完整历史，被 `--depth` 截断后会把**早在主线内的老 tag** 判成「不在 main 上」（§3.5 记过这个假象）。CI checkout 默认 `fetch-depth: 1`，故 CI 上只输出一条说明。在假象上报警比不报更糟——人会顺着错误结论去改分支模型。
  - **基准取本地 `main` 与 `origin/main` 中较新的那个，不是无脑取远端。** 这是编码过程中实测到的误报：`release.sh` 打完 tag 后若还没跑 `push-main.sh`，本地已含该 tag、远端还停在上一版，拿远端当基准会把**刚打好的 tag** 判成「还没合回主线」。它出现在发版的中间态，而人正忙着发版，最可能顺手把这条关掉。
  - **只判 `repo-v*` 号段。** `docs-v*` 等由各自规则管，一律套 main 祖先会误伤。
- **新增 `scripts/test-tag-lineage.sh`（14 条断言），已接入 `verify.yml` 与 `verify.sh`。** 这条断言必须有自己的回归：它一旦失效（比如重构时把 `merge-base` 那行写错），没有任何别的检查会发现，而失效表现恰好是**全绿**。断言成对写：干净仓库放行 / main 上新 tag 放行 / 游离分支上的 `repo-v*` 必须点名 / 游离的 `docs-v*`、`other-v*` 不得误伤 / 浅克隆必须跳过。
- **反向验证抓出了测试自己的两个洞，都已修**：① 号段过滤整条失效（`tag -l 'repo-v*'` 改成 `tag -l`）时测试**仍然全绿**——因为 ③④ 共用同一仓库，两个计数都变成 3，「应为 1」的断言凑巧对上；改为 ④ 独立建仓后注入立刻红 3 条。② 基准恒空（实现整个不跑）时 ④a/④b 因「什么都没输出」而假绿——补一条「确实进入了判断逻辑」的正向断言，再注入后 7 条齐红。五类注入（祖先判断恒假 / 去掉浅克隆跳过 / 号段过滤失效 / 基准只认远端 / 基准恒空）全部被捕获，还原后 14/14。
- **过程中又踩了两个「看起来测了、其实没测」的坑，写进注释免得再犯**：`git clone --depth 1 file://...` 必须用 **file:// 协议**，传本地路径会打印 `--depth is ignored in local clones` 然后给出完整历史，`is-shallow=false`，浅克隆那组测的根本不是浅克隆；`git init --bare` 的 HEAD 默认指向 `refs/heads/master`，不 `symbolic-ref HEAD refs/heads/main` 的话后续 clone 会看到「空仓库」，浅克隆组拿到的是「没有 main 也没有 tag」的告警路径。另修一处 `_sh（` 全角括号被吞进变量名的 `unbound variable`。
- **`verify.sh` 新增 CI 断言「CI 调用 tag 祖先关系回归测试」**，匹配 `run:` 行而非文件名（注释里提到也算命中，会把"其实没跑"判成绿）。反向验证：把 `run:` 改成注释 → 立刻报 1 错。
- **AGENTS.md §3.5「tag 与版本」补上机器校验说明**：写明 §4e 存在、两个实现细节为何如此、以及回归脚本入口。**本仓库自己仍不装那套 hook**——理由写在同一节与 §3.7，装它需要单独立决定。

## [repo-v1.1.43] - 2026-12-14

- **核查「装了芸编 skills 的项目，改动会不会真的走流程」——结论是三条路都断了，本次把三条一起接上。** 核查口径是用户原话：任何要改仓库内容的交互（文档/代码/配置），都该触发 skill、走工序、在独立分支 + 独立 worktree + 独立版本/tag 上改、验证通过才合并主线。逐条实测的结果是：**触发面、规则文本、执行强制力，三处都不成立。**
- **缺口一：日常语气的改动请求，一句话都不触发任何 skill。** 宿主 IDE 自动加载 skill 的唯一依据是 `description` 里的触发词，而原来的词全是「补文档、建文档规范、编排研发流程」这类**元语言**——描述的是"建设这套体系"，不是"你要改东西"。实测十句日常请求（加个接口／修个 bug／把超时改成 30 秒／加个环境变量／改一下 CI／更新 README／改设计文档／加个数据库字段／重构这个方法／升级依赖），**八句不命中任何 skill**。修法两层：`description` 显式列出第二类触发（加接口、加功能、调参数、改配置、改 CI、升级依赖、改表结构、改 README、重命名、删代码…）并写明命中即走工序、禁止直提 main；`When to Use` 加一整节「用户原话 → 表面看是 → 实际是 → 必须先做的事」对照表，判据压成一句可执行的话：**这次会话的产出会不会写进仓库？会，就命中。**
- **缺口二：生成的 `AGENTS.md` 标题写的是「AI 助手工作流建议」。** 全文 0 处「必须/强制」，改完直接提交 main 不会被任何东西阻止。改为「（强制，不是建议）」，九条逐条加约束（必须开独立分支 + worktree、验证没过不许合并、只有全部通过才合并回主线），新增 §8.0「三条禁止」——禁止直提 main、禁止未占号就动手、禁止拿"改动很小"当跳步理由。
- **缺口三：没有任何可执行的流程门禁。** 在生成出来的项目里实测 `git commit -m "直接改 main"`，一路畅通、无任何拦截——规则全靠 agent 自觉，而换个会话它就忘了。本次新增三个脚本随骨架分发：`githook-gate.sh`（门禁本体，有错必说清怎么改）、`install-hooks.sh`（装/查/卸，已有他人 hook 先备份）、`commit.sh`（提交壳）。`init_doc_system.py` 生成时自动装 `.git/hooks/pre-commit` 与 `pre-push`，`--no-hooks` 可关。
- **门禁拦什么，以及为什么只拦这些。** `pre-commit` 拦「在 main/master 上提交」和「提交信息里没有 `vX.Y.Z`」；`pre-push` 拦「推送未在 `docs/versions/registry.md` 登记的新 tag」。样式、措辞这类 review 能发现的不拦——**hook 一吵，人就会加 `--no-verify`，那就什么都不拦了**。逃生口只开三个且都要写明原因：`ALLOW_MAIN_COMMIT=1`（初始化/回滚/纯 CI 修复）、`ALLOW_NO_VERSION=1`、`ALLOW_PUSH_DIRECT=1`。
- **为什么提交要走 `./scripts/commit.sh`（本次最值得记住的一条）。** pre-commit 执行时 git **还没**把本次消息写进 `COMMIT_EDITMSG`，而**有的 git 发行版/外壳根本不把消息传给 hook**——实测在本机沙箱里 hook 收到的参数为空、stdin 为空、`COMMIT_EDITMSG` 还是上一次的内容。于是「提交信息必须带版本号」这条用 `git commit -m` 时拿不到消息：轻则退化成一句提示，重则**读到上一次的旧消息而恒真——看着在管，其实没管，测试还全绿**。`commit.sh` 把消息写进暂存区的 `.doc-commit-msg`，hook 从索引读，这是唯一在所有环境都成立的信道；它同时拒绝 `--no-verify`。
- **踩坑与修法**（都是"静默失效"，写下来免得再犯）：① macOS 自带 bash 3.2 里 `local x; x="$(f)"` 会把 `f` 丢进子 shell，函数内对全局变量的赋值随之丢失——消息来源判定因此永远走错分支，改用「函数打印来源 + 正文」的接口；② `local x="$GLOBAL"` 中命令替换先执行、`local` 稍后才赋空，同样恒空；③ `commit.sh` 没把 hook 的 stderr 合进 stdout，被拒时屏幕只剩 git 那句 "nothing added"，**真正的理由被吞掉**。
- **测试是成对写的。** 新增 `scripts/test-hooks.sh`（37 条）：该拒的必须拒、该放的必须放（分支 + 版本号放行、已登记 tag 放行、Merge/Revert 放行），另含「卸载后 main 直提恢复畅通」——用来证明前面那些红**确实是 hook 拦的**，而不是碰巧失败。反向验证两轮：把 main 检查改成 `if false` → 4 条红；把 staged 通道改坏 → 9 条红；还原后 37/37。已接入 `verify.yml` 与 `verify.sh`（匹配 `run:` 行，不只 grep 文件名——注释里提到也算命中，实测能把"CI 里其实没跑"判成绿）。
- **顺带修掉两处既有的门禁失信**：① `verify.sh` 的「README 声称生成 N 个文件」把 70/56/49/39 写死在脚本里，等于拿门禁自己抄的副本跟自己对账，**「改模板忘了改 README」根本抓不到**——改为从 README 表格实际读数（反向验证：改 README 一个数字立刻变红）；② `test-portable.sh` 的「H1 恰好 3 个」用 `grep '^# '` 计数，把代码块里的 shell 注释也数进去，实测多算 7 个，**在实现完全正确时恒红**——改为按围栏状态过滤，并补一条反向断言（代码块内的 `#` 必须原样保留）。中途我据此误判 `portable.sh` 的围栏判断有 bug 并改了它，新旧逻辑对比后发现结果完全一致（那 7 个 `#` 本就在围栏内、本就不该降级），**已回退该实现改动**，只留测试口径的修正。
- **`eng-doc-system` 1.15.0**：`SKILL.md` 触发面扩写 + `When to Use` 新增第二类表格；`_root/AGENTS.md.tpl` §8 改强制 + §8.0 + §8.3；`WORKFLOW.md.tpl` S6.5 第 1 步改用 `commit.sh`；README 的四组文件数同步（70/56/49/39 → 73/59/52/42）。
- 门禁全绿：`verify.sh` 179 项 0 错 0 警、`test-install` 82、`test-hooks` 36、`test-version-claim` 全过、`test-changelog` 全过、`test-release` 45、`test-portable` 50、`test-push-main` 19；跑完仍是非浅克隆（53 个提交）。

## [repo-v1.1.42] - 2026-12-11

- **把一次真实项目审查的六条方法论改进（R1–R6）落进 skill，另加两个新 skill。** 这批改动的共同点是：每条都来自**踩过并已修好的真实事故**，不是想出来的最佳实践。三个既有 skill 升 MINOR，两个新 skill 首发 `1.0.0`。
- **`parallel-work` 1.1.0**：补「tag 必须落在主线祖先」（实测：功能 tag 打在任务分支上，`merge-base` 为 false，tag 还在但"已发布"失去主线依据；附非浅克隆前置检查）；补「端口与本地资源隔离」（实测：端口硬编码导致多会话必然抢占，且配置项被上游插件整体覆盖后**写了也不生效**）；Core Principles 第 6 条扩为「环境自带，端口自占」。
- **`release-ops` 1.1.0**：补「号段启用即须登记」。实测形态：`docs-v1.0.x` 用到 81 个 tag 而登记表零记载，`next` 从 `v*` 推出，登记表只覆盖三分之一号段却毫无提示；「下一可用」栏失真时照它占号会撞正在进行的事。另明确「编号断档是信号不是错误，不补号」「一个提交只打一套号段」。**如实记录局限**：`version-claim.sh` 的 `next` 对分流号段视而不见，本版只写文档未改脚本。
- **`code-review` 1.1.0**：新增第 5 层「合并语义」。**单分支全绿 ≠ 合并后全绿**——冲突会被 git 拦住，语义冲突不会：两侧各自正确、merge 干净、测试还是绿的而线上是错的。三类真实形态（几何关系被另一侧改掉前提、双向守卫两侧单跑全绿合并必红、漏一行选择器使 14 条声明裸在根作用域而三端 1005/567/409 全绿只有 build 报错）。最低要求写死为"合并后跑全量测试 + 构建"。
- **新增 `doc-audit` 1.0.0**：文档体系审查。最有价值的是**断链三类归因**——同一个"断链 6 处"背后是三种修法完全不同的成因，其中「未纳管文件」在**当前工作区完全不报断链**，只有新 clone 才报，所以"本机跑断链检查全绿"不能证明任何事。另含号段治理核对与「规则缺口 vs 执行遗漏」的性质判断（多数看似"违规"的问题实际是规则缺口）。
- **新增 `ui-baseline` 1.0.0**：界面基线与量测。核心是三条硬规矩：视口必须由自动化 API 强制设定（`--window-size` 在 macOS 必被钳到 500px，给出 `(500−400)/2=50` 的指纹）、产出产物**之前**先断言 `innerWidth`、截图必须与数值同源且冲突时以数值为准。附反证法三组，用于审已有结论而不是直接相信。
- **门禁补一条覆盖全部分发脚本的检测。** `$var` 后紧跟全角标点会被 bash 吞进变量名，`set -u` 下报 `unbound variable`，**真正的错误信息打不出来**。本仓库此前已踩五次，但检测只覆盖**生成骨架**里那一份 `version-claim.sh`，`skills/*/scripts/` 下实际分发的脚本无人检查——于是 `release.sh` 两处、`version-claim.sh` 两处长期以"绿灯"状态存在。现已在 `verify.sh` 对每个 skill 的脚本加断言，并修掉这四处。**反向验证过**：注入真实形态（`$TAG，`）断言变红，而 `bash -n` 始终是绿的——这正说明语法检查发现不了它。
- **导航文档同步**：`AGENTS.md` §1 表格改为 7 个 skill 并写明版本，§3.6 触发规则表补两行；`README.md` / `README.en.md` 的 skill 清单与配合说明同步（`verify.sh` 会核对三份导航文档里的版本号与实际 `VERSION` 一致）。
- 门禁全绿：`verify.sh` 0 错 0 警、`test-install.sh` 82 通过、`verify-changelog.py` 通过、`test-version-claim.sh` / `test-changelog.sh` / `test-release.sh` 全过；跑完仍是非浅克隆。

## [repo-v1.1.41] - 2026-12-08

- **四个执行型 skill 把「先加载再动手」写进包内，随安装分发。** 此前 `AGENTS.md` §3.6 的触发规则只在芸编仓库内生效：`scripts/install.sh` 只复制 `skills/<name>/`，不复制仓库根 `AGENTS.md`，因此其他用户装到用户级或项目级后仍可能「关键词出现过，但一次都没加载」。
- **四个 skill 均升到 1.0.1**：`code-review` / `release-ops` / `env-promotion` / `parallel-work` 的 frontmatter `description` 追加「命中上述触发词必须先加载本 skill」，Workflow 开头补一条执行提醒；各自的 `VERSION`、`metadata.version`、`CHANGELOG.md` 同步。
- **边界不变**：只说明何时加载本 skill，不复制 §3.6 的多 skill 顺序与 §3.5 的 trunk-based 线路；那些仍归各项目自己的 `AGENTS.md`。
- 发版按 §3.5 走完四道门禁后用 `release.sh` 打 tag。

## [repo-v1.1.40] - 2026-12-07

- **给「涉界面」形态补上第二个填满的示例：[yunbian-web-demo](https://github.com/PengCheng-H/yunbian-web-demo)。** 已有的 `yunbian-demo` 是纯后端（`ui=false`），它把「一份填好的文档该写多深」讲透了，但**涉界面项目多出来的那部分它答不了**：视觉方案怎么定、资源目录怎么分层、发布与回滚记录怎么写、上线截图按版本怎么归档。这两个示例是互补关系，不是替代。
- **示例内容**：一个虚构的 B2B 订货台，`full × ui=true`，78 个文件。5 个版本的真实演进轨迹（`v1.1.0`→`v1.4.1`）各一篇 implemented 文档、5 条真实上线记录、一次完整的 S10-R 审查报告（结论「有条件合格」+ 两个 P1 为什么没修完）、3 个模块的 PRD 与需求编号、视觉方案与资源目录分层。
- **刻意写了三处「不做」及理由**，因为示例的价值有一半在于**它拒绝做什么**：不发布独立文档站点（维护没人访问的站点成本不是零）、`v1.1.0/v1.3.0/v1.4.1` 无截图素材目录（三版界面零变化，硬凑一张反而误导）、`miniprogram/android/ios` 三个载体目录已实际删除（只交付浏览器前端，空壳目录只会让人以为漏了）。这三处正好各自对应 `v1.1.35` 修的一个缺陷。
- **顶层 README 开篇就声明这是虚构项目**，公司、人、订单、发布记录、事故全是编的，代码不在该仓库。不写这句，陌生人会把订货台当成真实项目去学它的结论——而结论恰恰是不能照抄的部分。
- **示例自己也过了这次修的 `else` 分支**：`verify` 报「骨架由 1.14.3 生成、当前 1.14.4」并给出「只改 JSON 的 version、别跑 `--force`」，照做后立刻 `全部通过 ✓`。这是新分支的第一次真实使用，验证了它不是只会在门禁里绿。
- **README 的示例指引改成对照表**，按项目形态选看哪个，并说明两个示例各自答什么问题。
- 新仓库克隆后独立复验：`全部通过 ✓`、0 处 TODO、0 处占位符。默认分支 `main`，未保留 `master`。

## [repo-v1.1.39] - 2026-12-07

- **修掉一条「说得对但没有出路」的警告：骨架版本落后、却一个文件都不缺时，`verify` 只说「迁移由人决定」。** 这种情形不是「需要迁移」，是「台账版本号没跟上」（典型：迁移做完了，唯独忘了改 JSON 的 `version`）。而原来的唯一分支是「列出缺失文件 + 重跑 init」——零缺文件时它什么都不列，人手里的动作全都不成立：没有文件要补，跑 init 只是往 `history` 追加（顶层 `version` 不动），上 `--force` 会把已填内容全重写。于是现实处理方式是「忽略警告」或「手工改 JSON」。
- **修法**：新增 `else` 分支，给出确定结论与具体动作——不缺任何文件、骨架能力已对齐 `cur`、只需把 `docs/.doc-system.json` 的 `version` 改成 `cur`（`history` 保留原记录别删），并明确劝阻 `--force`。
- **`verify.sh` 配套 5 条断言**，其中两条是反向的：真有缺文件时必须回到「列清单 + 重跑 init」（新分支不许盖掉原行为），有缺文件时不许说「不缺文件」（否则人只改版本号不补文件）。
- **反向验证**：删掉 `else` 分支的提示内容 → 3 条断言变红；还原 → 0 错 0 警。
- 门禁全绿：`verify.sh --strict` 0 错 0 警，跑完仍是非浅克隆。

## [repo-v1.1.38] - 2026-12-07

- **查出模板里的第四个「文档承诺了、产物没有」的缺陷，也是同类里最严重的一个：两个号段的机制根本不存在。** 六份文档（`versions/registry.md.tpl` §二、`versions/README.md.tpl`、`WORKFLOW.md.tpl` 三处、`AGENTS.md.tpl`、`references/pipeline.md`、`agent-rules.md`）反复强调「`vX.Y.Z` 与 `docs-vX.Y.Z` 是**两个独立号段，各自计数、互不占用**」。而 `version-claim.sh` 里 `docs-v` 只出现在 commit message 与提示文案里，**唯一键取的始终是版本号**——于是 `claim docs-v1.2.3` 会被判「`v1.2.3` 已被占用」，`next` 也只有一池。**模板教人用的功能，脚本里没有。**
- **为什么这个比前三个更糟**：`v1.1.35`（载体目录）、`v1.1.36`（接入盘点表）、`v1.1.37`（门禁自毁）都是**校验器误报/副作用**——照文档做被拦住，人立刻知道有问题。这一个相反：**照文档做，脚本一声不响地按错的规则办**。纯文档改动会被算进功能号池、`docs-v` 号永远抢不到、`check` 也永远发现不了。也就是「我以为用上了，其实没有」，且没有任何信号。
- **唯一键的正确建模**：`(号段, 版本)` 复合主键，渲染成 tag 名。`号段=v + 版本=v1.2.5 → v1.2.5`；`号段=docs-v + 版本=v1.2.5 → docs-v1.2.5`。**因此注册表版本列只写裸号 `vX.Y.Z`**，`docs-` 前缀由号段列表达——写进版本列会拼成 `docs-docs-v1.2.5`。这条反直觉，人一定会写错，所以校验器专门给它一句点名错误（而不是笼统的「格式不对」）。
- **`version-claim.sh.tpl`（+195/−60）**：新增 `key_of()` / `_strip_key()`；`registry_versions()` / `registry_status()` / `registry_line_no()` 全部改读**两列拼 key**；`next_version()` / `guess_line()` 新增号段参数，**按号段分别计数**（`next` 与 `next --docs` 各算各的）；`cmd_claim` 接受 `docs-v1.2.3` 直写、行里版本列落裸号；`land` / `release` / `worktree` 保留 `docs-` 前缀不再强改成 `v{...}`；`check` 的 tag 列举改为同时匹配 `v[0-9]*` 与 `docs-v[0-9]*`。
- **`verify_doc_system.py`（+25/−8）**：号段列只允许 `v` / `docs-v`；唯一键改为按号段拼装；版本列误写 `docs-v1.2.3` 时点明「版本列只写 `vX.Y.Z`，前缀由号段列表达」。
- **`registry.md.tpl`（+37/−8）**：号段表补「占用表版本列怎么写 / 最终 tag 是什么」两列，并加一句「唯一键是版本列 + 号段列的组合，不是版本列本身」；常用命令补 `next --docs`、`claim --docs`、`land docs-v1.2.3`。
- **`verify.sh` 新增 §「两个号段各自独立计数」**：同一版本号在两个号段下必须能共存；各自 `land` + `check` 通过；`next` 与 `next --docs` 返回不同池的号；两条反向断言——版本列误写 `docs-` 必须被点名、非法号段值必须被点名。
- **本轮反向验证抓出断言自己的两个假信号**：① `set -o pipefail` 下 `python3 ... | grep -q` 命中即退出，上游收到 SIGPIPE，整条管道非零 → 断言**假红**，改用 `case "$out" in *"..."*)`；② 反向注入的行追加到文件末尾，落在占用表之外，校验器按表头锚定根本没读到 → 断言**假绿**，改为「找到表头、再找到表尾、插进去」。**断言本身也需要被验证。**
- **端到端反向验证**：把 `registry_versions()` 退回「忽略号段列」→ `verify.sh` rc=1，失败项正是 `✗ next 没有按号段分池`；还原 → 0 错 0 警。
- 门禁全绿：`verify.sh` 0 错 0 警，跑完仓库仍是 47 个提交（非浅克隆）。

## [repo-v1.1.37] - 2026-12-07

- **查出「仓库反复变浅克隆」的真凶：门禁自己。** `skills/eng-doc-system/scripts/skill_selfcheck.sh` 为比对上游版本，对**来源仓库自己**执行 `git fetch --quiet --depth 1 origin <branch>`。而来源仓库正是芸编本身，于是**每跑一次 `verify.sh`，本仓库就从 46 个提交掉回 1 个**，写出 `.git/shallow` 并把当时的 `HEAD` 标成 graft 边界——而 `verify.sh` 自己 rc=0、**0 错 0 警**。这是本轮最讽刺的一处：一个专门用来发现问题的东西，在通过的同时把环境弄坏了，还留给人一个绿结论去继续干活。
- **为什么它能一直隐藏**：`repo-v1.1.34` / `v1.1.36` 两次都在「查 tag 为什么不一条线」，两次都归因到浅克隆，两次都修好了——**然后下一次跑门禁又变回去**。修的是症状，没修来源。真正的判据是那句被忽略的观察：**边界点每次都恰好等于当时的 `HEAD`**。graft 边界只可能由 `--depth` 类 fetch 写出，而本机没有别人在拉这个仓库。
- **修法（`skill_selfcheck.sh`）**：本地 `origin/<branch>` 有值就直接用，**一次网络都不发**——原先无论如何都先 fetch，纯属浪费且致命；确需更新时才做定向 fetch，**不带 `--depth`**（`git fetch origin +refs/heads/<b>:refs/remotes/origin/<b>`），增量代价远小于改坏别人的历史视图。**一个只读的版本比对，无权改写来源仓库的 ref 与 shallow 状态。**
- **顺手修掉同一函数里的死代码**：`found = None` 写了两遍，第二遍把 `cached_notice`（24h 缓存里查到的更新）整个覆盖掉——缓存分支形同不存在。
- **`verify.sh` 新增「门禁没有弄坏仓库视图」结账段**：开头记 `is-shallow-repository` 与 `rev-list --count` 基线，结尾比对。**这条才是抓住本类问题的关键**——单看 §4d 只会说「现在是浅克隆」，看不出是谁干的，于是人被引去怀疑 clone 方式（这正是前两次误判的路径）。新断言直接指出「门禁跑完把仓库变成了浅克隆（46 → 1）」，并提示去查 `skills/*/scripts/*.sh`。
- **反向验证**：临时注入一行 `git fetch --depth 1` → 新断言报 `✗ 门禁跑完把仓库变成了浅克隆（46 个提交 → 1 个）`、整体 rc=1；还原 → 0 错 0 警。不只跑绿，证明它在缺陷下确实变红。
- **`AGENTS.md` §3.5 纠正自身的错误建议**：删掉「备份后删 `.git/shallow`」，改为只用 `git fetch --unshallow`，并写明 `v1.1.34` 那版为何危险（删标记不补对象 → HEAD 变孤立根、`count` 仍是 1、全部 tag 判不在 main 上、`fsck` 只报 dangling 一声不响）。
- **重要提醒**：**只改仓库源码不够**。已安装副本（`~/.workbuddy/skills`、`~/.trae-cn/skills`）里仍是 `--depth` 版，只要它被执行，仓库还会变浅。**发版后必须 `./scripts/sync-local.sh` 重新安装**，否则旧副本继续作恶。
- 门禁全绿且视图完好：`verify.sh --strict` 0 错 0 警、跑完仍是 46 个提交；install 82 / portable 49 / release 45 / push-main 19 / 版本号抢占 / CHANGELOG 自测全过，连跑 7 个脚本后仍是 46 个提交。

## [repo-v1.1.36] - 2026-12-07

- **修掉第二处「文档要求写、工具却报错」的矛盾：接入盘点表的旧文件路径被判成悬空引用。** `adoption/00-接入盘点.md` 的判废四选项（保留 / 合并 / 改写 / **废弃**）要求逐行写出旧文件路径，而判为「废弃 / 合并」的那些**按定义就不存在了**。悬空引用检查照查，于是一份**填得完全正确**的接入盘点表必然报一堆悬空。为了不报警，人只能不写路径——而"能追到具体文件"正是这张表唯一的价值。修法：新增 `_CODE_REF_HISTORICAL`，豁免 `docs/adoption/` 下的悬空检查（该文件接入后即冻结，路径笔误不影响任何现行决策）。
- **反向验证**：去掉豁免 → `✗ 接入盘点表里记录旧文件路径被当成悬空引用`；在 `adoption/` 之外注入一条真实悬空 → 仍报 `悬空引用: docs/note.md`。两条断言各自在缺陷下变红，证明豁免没有开到「整个仓库都放过」。
- **`verify.sh` 新增 §「接入盘点表的旧文件路径不作悬空引用」**，同时锁住「该免的免」与「该报的报」。
- **纠正 `repo-v1.1.34` 里一处危险的修复建议**。那一版说「备份 `.git/shallow` 后删除（父提交对象本地齐全），历史立即恢复」。**照做会毁掉历史**：这份浅克隆的父对象并不齐全，删掉 shallow 后 `8df4721` 变成孤立根提交，`git rev-list --count HEAD` 仍是 1，而 35 个 tag 全部变成「不在 main 上」——比修复前更糟，且 `fsck` 只报 dangling、**一声不响**。正确命令是 `git fetch --unshallow`：它先补齐对象再解除标记。本次实测：unshallow 后 45 个提交、根提交为 `ffdde83`（初始提交）、35 个 tag 逐一核对全在 `main` 的祖先链上、`fsck` 无 missing。
- **教训**：`git rev-list --count` 返回 1 与「历史真的只有 1 个提交」看起来完全一样。判断"能不能删 shallow"必须验证**父对象是否存在**（`git cat-file -e <parent>` 或直接 `fetch --unshallow`），不能因为"本地看着挺全"就删。
- 门禁全绿（历史完整后）：`verify.sh` 0 错 **0 警**；install 82 / CHANGELOG 校验通过。

## [repo-v1.1.35] - 2026-12-07

- **修掉一处「文档说删、工具说补」的自相矛盾**。`assets/export/README.md` 明写「项目不用某载体就把对应子目录删掉——留空壳只会让人以为漏了」，但 `verify_doc_system.py` 把 `export/{ios,android,miniprogram}/README.md` 当成必备产物：照文档删完，收到的是「缺 3 个文件……**重跑 init 即可补齐**」，同时多出 3 条断链。**而重跑 init 恰好会把三个目录重新建出来，与文档正相反。** 用户只能在「信文档」和「信工具」之间二选一，两种选择都是错的。
- **发现的场景**：一个只交付浏览器前端的示例项目按文档删掉三个不适用载体目录后，verify 报「可能上次 init 被中断」。这不是理论问题——**是照着模板自己的规则做出来的**。
- **修法**：新增 `CARRIER_OPTIONAL_DIRS`，把这三种目录登记为「不适用就删掉」的合规表达：`check_manifest` 的缺文件统计里剔除它们，`_lite_absent` 里豁免指向它们的断链。**范围严格限定这三个**——`export/web/` 仍是必备，删了照旧报警。
- **反向验证**（不只跑绿）：① 去掉缺文件豁免 → `✗ 删掉不适用载体目录后仍被当成缺文件`；② 去掉断链豁免 → `✗ 删掉不适用载体目录后出现断链报警`；③ 删掉必备的 `export/web/` → 仍报 `缺 1 个文件`。三条断言各自都能在缺陷下变红，说明豁免没有开到「什么都放过」。
- **`verify.sh` 新增 §「删掉不适用载体目录不被当成缺文件」**，含 3 条正向 + 1 条反向断言，把「豁免范围过大」也挡在门禁上。
- **模板同步**：`assets/export/README.md.tpl` 补一句「删掉这三个目录后 verify 不会报缺文件、也不会报断链，但 `web/` 删了会报」，并提醒删完要把本文与上级 README 里指向它的行一并删掉——**别只删目录**。
- 门禁全绿：`verify.sh` 0 错 0 警；install 82 / CHANGELOG 校验通过。

## [repo-v1.1.34] - 2026-12-07

- **查清「tag 和 main 不一条线」的真实来源：本地是损坏的浅克隆，不是仓库历史分叉**。`.git/shallow` 里堆了 5 个 graft 边界点，其中一个是当时的 `HEAD` 自己。graft 边界会被 git 当成根提交，于是两条最基本的判断全部反向：`git rev-list --count HEAD` 返回 **1**（真实 43），`git merge-base --is-ancestor` 把早已在主线内的 `repo-v1.1.30` 判成「不在 main 上」。此前把它归因为「显示层错觉」只对了一半——**GitHub 的 Tags 页排序确实会误导，但本机这条更狠：它让本地命令直接说谎**。
- **修复方式（本条已在 `repo-v1.1.36` 更正，勿照做）**：那一版写的是「备份 `.git/shallow` 后删除」，并称父提交对象本地齐全。**这个前提是错的**——在对象未补齐时删 shallow，会让 HEAD 变成孤立根提交且不报错。正确做法是 `git fetch --unshallow`（先补对象再解除标记）。详见 `repo-v1.1.36` 第二条。
- **`AGENTS.md` §3.5 补第三条历史提醒**：读拓扑之前先确认 `git rev-parse --is-shallow-repository` 为 `false`。附诊断与修复命令，并记下 `git fetch --unshallow` 在多会话同时操作该仓库时会报 `shallow file has changed since we read it`——**那是并发写冲突，不是网络问题**，等对方结束再重试；若不看这条，很容易误判成「远端拒绝」而去改远端配置。
- **`verify.sh` 新增 §4d「本地仓库视图完整性」**，把这类静默失效挡在门禁上：非浅克隆判 ✓；`CI=true` 时视为 `actions/checkout` 的默认行为，判 ✓ 不算错；本地边界点 **>1 判错误**（历史命令已不可信，此时任何线路结论都是假的），边界点 1 判警告。**为什么用边界点数量而不是布尔**：CI 拉下来就是 1 个边界点的正常浅克隆，一刀切会让 CI 永远红；而多个边界点只可能来自反复 `--depth` fetch，那是本地视图被切碎的确定性证据。
- **反向验证**（不只跑绿）：注入 3 个边界点的 `.git/shallow` → §4d 判错、`verify.sh` rc=1；删除后 → 恢复 0 错 0 警。这样断言才证明得了自己会在缺陷下变红。
- 门禁全绿：`verify.sh --strict` 0 错 0 警；install 82 / portable 49 / release 45 / push-main 19 / 版本号抢占 / CHANGELOG 自测全过。

## [repo-v1.1.33] - 2026-12-07

- **补上 `repo-v1.1.32` 漏提交的实现，修复 main 红灯**。`verify.sh` 里「`--ui no` 重跑后清理陈旧产物」的三条断言已随上一提交进库，但对应的 `init_doc_system.py` 实现（`prune_stale_outputs` 与 `_template_for_output`）留在工作区未提交——**断言在等实现**。本地因为工作区带着那份未提交代码而全绿，CI 拉已提交版本则红：`✗ --ui no 重跑后视觉方案仍在`、`✗ assets/ 仍在`、`✗ 台账 ui=True`（ubuntu 与 macos 双平台各 3 条）。
- **根因是我把半成品推上了 main**：提交时只按文件名挑了 4 个文件，但 `verify.sh` 里已混入另一处并行工作的断言；`git status` 只显示「文件被修改」，看不出**同一个文件里混了两个来源的改动**。上一提交的描述里写的「与 repo-v1.1.31 无重叠」正是错的判断。
- **教训（写进流程）**：多会话并行时，`git add <文件>` 不够——同一个文件可能含两人改动。提交前必须 `git diff --cached` 逐段确认，或对混改文件用 `git add -p` 分段暂存。
- **实现内容**：`--ui no` / `--mode lite` 重跑时，删掉「本模式不该有、但上一轮生成留下的」产物。判定方式是**拿上一轮参数重新渲染、逐字节比对**——相等说明没人填过可以删，不等说明用户写过一律保留；生成器无权判断「你写的这份视觉方案已没用」。`old_mode` / `old_ui` 必须取台账里的**上一轮**值，用本轮参数比对永远不相等、什么都删不掉。
- **验证**：`verify.sh` 0 错 0 警（含三条陈旧产物断言转绿）；install 82 / portable 49 / release 45 / push-main 19 / version-claim / changelog 全过。

## [repo-v1.1.32] - 2026-12-07

- **把仓库警告清零，并给「警告」定性分类**。此前 `verify-changelog.py` 每次运行都打印 4 条 `⚠`：`v1.1.7/8/9` 有条目无 tag、加一条汇总。问题是这三个 tag **永远不会补打**（已决策：补标会让三个 tag 指向同一提交），所以它们是**恒定噪音**——真正的警告一旦出现，会被这 4 条淹没。这正是「警告累积」的机制：不是没人管，是管不了。
- **区分两种「不是错误」的提示**，语义不同、处理方式不同：
  - `⚠ 待处理提示`：正常中间态（如最新条目尚未打 tag），发版后自行消失，**保留显示**。
  - `· 已申明的历史特例`：已决策、永久不会消失，**默认静默**，`--verbose` 可查。
  - 默认输出加一行 `· N 条已申明的历史特例未列出（--verbose 查看；不是待处理项，不会消失）`，保证「不显示」不等于「看不见」。
- **`test-push-main.sh` 消掉 git 自身的一条噪音**：首推场景故意 clone 空 bare 仓库，git 会打印 `warning: You appear to have cloned an empty repository.`，混在测试输出里易被误读为失败。改为**只过滤这一句**（不是 `2>/dev/null` 全吞）——实测确认 `2>/dev/null` 会连 `fatal:` 原文一起吞掉，真失败时只剩一句「静默失败」。注入损坏仓库验证过：`fatal: repository ... does not exist` 原样保留且 rc=1。
- **反向验证警告分级没有削弱门禁**：删掉 `v1.1.8` 的申明引用行 → 仍报 `✗ 有条目但不存在该 tag，且未在条目内申明原因`、rc=1；临时仓库造「最新条目无 tag」→ 仍出 `⚠ 最新条目尚无 tag（正常中间态）`。两条路径都还在。
- **验证**：`verify.sh --strict` 0 错 0 警；`verify-changelog.py` 0 条 `⚠`、rc=0；test-install 82 / portable 49 / release 45 / push-main 19 / version-claim / changelog 全过且**无任何 warning 输出**。

## [repo-v1.1.31] - 2026-12-07

- **`eng-doc-system` 1.14.0 → 1.14.1：修掉三个「陌生人照 README 走必撞」的缺陷。** 起因是把自己的仓库当成第一次接触的陌生用户，在隔离 `HOME` 里从零跑了一遍完整路径（装 skill → 生成骨架 → 占号 → 验收），而不是读代码推断。

  1. **生成出来的 `scripts/version-claim.sh` 不可执行**（`0644`）。README 与 `WORKFLOW.md` 教的都是 `./scripts/version-claim.sh claim ...`，实测 `Permission denied`（rc=126）。根因是 `init_doc_system.py` 用 `write_text` 落盘、而模板本身是 `.tpl` 不需要执行位——两者都不带 `0o111`。修法：生成 `.sh` 后补执行位，并对**存量项目**做自愈（重跑一次自动补上，内容用 `cksum` 验证一字未改）。此前 `verify.sh` 端到端只验证「文件生成出来了」，从不验证「生成出来的东西能不能按文档说的方式跑」——**文档承诺与产物能力之间没有断言**，这是最容易被漏的一类缺口。
  2. **README 声称「会生成 60 个文件」，实测 70 个。** 陌生人装完会数文件对账，数字对不上就会怀疑装坏了。实测四组合：`full/yes` 70、`full/no` 56、`lite/yes` 49、`lite/no` 39；README 改为实测值并补四组合对照表，同时新增门禁断言把四个数字钉住。
  3. **新项目第一次占号，报错只说「远程 origin 上没有分支 main」**。新项目刚 `git init` 时没有 `origin`，用户看到这句只会以为脚本坏了；更要紧的是**没人告诉他和"单人顺序开发可以跳过占号"**。新增 `remote_hint()` 区分「没配远端」与「配了但没推」两种成因，前者给出「可跳过占号」与「建远端并推」两条出路。

- **三条都做了注入缺陷的反向验证**（删 `chmod` → 红 2 条；删一个模板 → 会计数断言红 4 条；两种远端场景文案各自断言），确认断言不是恒真。`verify.sh` 51 → **131 条断言**（0 错 0 警），`test-install.sh` 82/82，`test-version-claim.sh` 新增 2 条全过，`verify-changelog.py` 通过。
- **方法论层面的收获**：这三个缺陷靠读代码、读文档、跑单元测试全都发现不了——代码逻辑没错、文档自洽、测试也绿，错的是「文档承诺的用法」与「产物实际能力」之间的缝。以后新增能力，除「功能对不对」外要加一条断言：**照文档写的命令真能跑吗**。

## [repo-v1.1.30] - 2026-12-07

- **修掉 §3.5 与现实的矛盾**：上一版写成「`main` 只经 PR 合并；不允许直接 commit」，但本仓库是**单人仓库、`main` 分支保护未开启**（`gh api .../branches/main/protection` 返回 404），实际上一直是直接提交。**规矩写成做不到的事比不写更糟**——下个会话会以为自己必须开 PR 然后卡住。改为按场景分档：日常小改动允许直接推 `main`（本地三道门禁必过，推送后 CI 兜底）；并行多任务用 `parallel-work` 开 worktree + 短命分支；需要审阅记录时才走 PR。并写明**约束是「门禁不能跳过」，不是「必须走 PR」**，将来加了协作者或开启保护再升级为硬要求。
- **`verify.sh` 新增 `--strict`**：警告也算失败，退出码 1；未知参数退出码 2。默认模式保持「有警告仍 exit 0」（本地开发友好，否则会逼人写 `|| true`）。**CI 已切到 `--strict`**——此前有警告时 CI 仍判绿，警告只增不减最终无人再看；本仓库确实有过「`verify_doc_system.py` 只记 warn、退出码 0，导致门禁形同虚设」的先例。
- **复核了两类潜在隐患，确认当前不发作**：① 全仓库扫描 `$var` 紧跟中文标点的写法，无残留；② `verify.sh` 里 20 余处 `[ cond ] && ok || fail` 模式，因 `ok`/`fail` 都是 `echo`（恒返回 0）故不会误触发，属可接受写法，未改动（避免为纯风格偏好制造无谓 diff）。
- **验证**：`verify.sh --strict` 0 错 0 警；`--strict` 在构造 1 条警告时确实 exit 1、默认模式 exit 0、未知参数 exit 2（三向实测）；install / portable / release / push-main / version-claim / changelog 六套回归全过。

## [repo-v1.1.29] - 2026-12-07

- **统一本仓库自己的分支与发版线路**：`AGENTS.md` 新增 §3.5「分支与发版线路」。此前 `AGENTS.md` 只定义了发版的**命令**（`release.sh`、`push-main.sh`），从没回答「代码从改动到发布沿哪条边流动」——分支模型那格在 `pipeline.md` 里长期只是占位符。结论：**trunk-based，单条长命分支 `main`**，理由是**部署能力决定线路**——本仓库只有 `verify.yml` 与 `release-meta.yml`，无测试/预发/生产环境，`develop` / `release/*` 没有任何环境去消费，只会多出两条长期不同步的空转分支。
- **说清三种「看着不在一条线」的真实成因**（用户反馈的现象）：① `repo-v1.1.7/8/9` 版本号断档（当时三次改动攒成一次提交）；② GitHub Tags 页按 tag **创建时间**排序，与提交拓扑顺序不是一回事；③ tag 打在纯 `CHANGELOG` 提交上（如 `v1.1.27` → `5211de8`），从图上像飘在代码外。**结论是不用改历史**：27 个 tag 全部是 `main` 祖先、38 个提交零 merge，拓扑本身没有分叉，改历史只会制造新的不一致。
- **补两条新规矩**：`CHANGELOG` 条目与 `VERSION` 必须与本次改动**同一个提交**（tag 才落在承载变更的提交上，不再单独补纯文档提交）；合并一律 **squash**，保证 `main` 上一个提交对应一条 `CHANGELOG` 条目。
- **`verify.sh` 新增线路门禁**（4c）：断言 `AGENTS.md` 含该小节，且含 `trunk-based` / `squash` / `annotated` 三要素；反向断言「分支职责表里不得出现 `develop` / `release/` / `hotfix/`」。做了正反两向验证——删整节报 3 错、改回简化 GitFlow 并加 `develop` 报 2 错、还原后 0 错 0 警。
- **顺手修一个老坑**：新断言里 `$kw（` 的全角括号被 bash 吞进变量名，`set -u` 下报 `unbound variable` 而非预期的错误信息（rc 从 1 变 137）。已改 `${kw}`——这是本仓库第四次踩同一个坑，`install.sh` 与两个测试脚本里的注释都记过。
- **验证**：`verify.sh` 0 错 0 警；install / portable / release / push-main / version-claim / changelog 六套回归全过。

## [repo-v1.1.28] - 2026-12-07

- **修 `install.sh` 的 Trae 落点缺陷**：`--host trae` 原先写死用户级 `~/.trae/skills`，而 Trae 国内版读的是 `~/.trae-cn/skills`。在只装国内版的机器上，命令 **rc=0、打出 "installed"**，文件却落到 IDE 永远不看的位置——静默失效，比报错更危险。现改为按本机版本探测（存在 `~/.trae-cn` 即落 `~/.trae-cn/skills`，否则 `~/.trae/skills`）；项目级不受影响，两家同为 `<项目>/.trae/skills`。此路径规则由 Trae 自带 `skill-creator` 文档明确印证（"CN → `~/.trae-cn/skills`"、"Project skills are always `<workspaceFolder>/.trae/skills/`, including on CN"）。
- **新增 `scripts/sync-local.sh`**：多宿主日常同步。`git pull --ff-only` → 依次 `install.sh` 到各宿主 → 逐个副本核对 `VERSION` 与 `.install.json` 是否一致。默认组合 `workbuddy + trae`，刻意**不**默认 `--host all`——那会在用不到的宿主目录铺一堆副本。`--dry-run` 只打印落点，`--no-pull` 跳过拉取。`--ff-only` 让本地分叉时**停下报错而非悄悄造 merge commit**，同步脚本不替人做合并决策。
- **测试补 9 项并做反向验证**：`test-install.sh` 73 → **82** 项。新增 6a（无 `.trae-cn` 落国际版）、6a2（**有** `.trae-cn 必须落国内版，且不得再写无人读的 `~/.trae`）、6a3（项目级与版本无关）。用注入缺陷的方式反向验证过：把探测逻辑改回写死，恰好这两条断言变红（80 通过 / 2 失败），还原后 82/82——确认断言有真实约束力而非恒真。
- **文档同步**：`docs/跨工具适配矩阵.md` 两处 Trae 条目从"在 CN 版上会装错"更新为"已修 + 探测规则"，验证状态改标"官方文档印证 + 落点实测"；README 中英文的 `--host trae` 注释与安装示例补上 `sync-local.sh`。
- **验证**：`verify.sh` 0 错误 0 警告；install 82 / portable / release / push-main / version-claim / changelog 全过。

## [repo-v1.1.27] - 2026-12-07

- 新增两个 skill：`parallel-work` 1.0.0（多分支与并行会话工作区）、`env-promotion` 1.0.0（环境提升线路）；`eng-doc-system` 1.12.1 → 1.14.0 接入阶段技能注册表与环境提升线路。skill 总数 3 → 5。

- **新增 `parallel-work` 1.0.0**：同一仓库并行跑多个任务时，出事的往往不是写代码，而是工作区互相踩、分支说不清归属、会话断了接不上。把「一个任务 = 一条短命分支 + 一个独立 worktree + 一条本地台账」变成可执行动作：`SKILL.md` 6 条原则 + 6 步 Workflow；`references/branch-lifecycle.md`（命名、基线、rebase/merge 判据、合并走 PR + `merge-base` 校验、保护与删除判据）、`worktree-guide.md`（隔离边界、目录约定、环境补齐、反模式）、`coordination.md`（台账与交接）；`assets/session-handoff.md.tpl`；`scripts/task-worktree.sh` 的 `new`/`list`/`status`/`close` 幂等、拒绝覆盖目录、拒绝关闭脏 worktree、只移除 worktree 不删分支。**边界**：不管版本号——worktree 不隔离 `refs`，涉及发版仍须先按 `release-ops` 远端占号。
- **新增 `env-promotion` 1.0.0**：补掉此前只有 `<!-- TODO -->` 占位符的空白——`references/pipeline.md` §九 的「分支模型」那格长期只能填一句「简化 Git Flow」就交差，「谁往哪合、合之前要什么、hotfix 回灌到哪」全在口头。给出三条线路（简化 GitFlow / trunk-based / 环境分支）的拓扑与选型判据——**以部署能力为准**，因为测试与开关能补、部署系统补不了；trunk-based 下回灌问题直接消失。每条提升边独立的准入、签核与留痕，强调**准入先于合并**（合完再补测等于环境已被污染）、签核人不能是提交者本人。`references/backflow.md` 区分「回灌」与「反向提升」反模式，hotfix 顺序固定为**修 → 回灌 → 删分支**。`scripts/promotion.sh` 的 `check`/`map`/`record` **只读**：不 merge、不 push、不改分支保护。
- **`eng-doc-system` 1.12.1 → 1.13.0：阶段技能注册表**。工序地图一直回答了「走到哪一步、谁确认、产出什么」，却没回答「到这一步该叫哪个 skill」——结果要么 agent 全凭记忆漏掉现成能力，要么用户每次手动点名。生成的 `docs/WORKFLOW.md` 新增第六节作为**项目内唯一真源**（阶段 → skill → 执行模式 → 安装命令），`AGENTS.md` 与 `docs/README.md` 只放指针。三种模式写明语义：`auto` 未发现则**降级为 `suggest`、绝不假装执行**；`suggest` 只给命令等人确认；`manual` 仅点名。两条硬边界：`auto` 不跳过 skill 内的人工门禁；「发现」看宿主列出的 `name` + `description` 元数据，不是看目录里有没有文件。
- **`eng-doc-system` 1.13.0 → 1.14.0：接入环境提升线路**。注册表加 S5 → `env-promotion`（`suggest`）；`pipeline.md` §九 补「分支模型不是填名字」的说明与指针；`skills-integration.md` 加五个 skill 的交界表与顺序关系 `parallel-work`（开空间）→ 提升 → `release-ops`（占号打 tag），顺序颠倒会让「生产是什么」失去两个答案。
- **门禁补一个静默失效**：`verify_doc_system.py` 里同类缺项只记 warn、退出码仍 0，等于模板被删掉也全绿。已在 `verify.sh` 加**硬断言**——注册表必须含 `env-promotion` 与「提升线路」。做了正反两向验证：删行必红（`rc=1`）、还原必绿（`rc=0`），确认不是恒真断言。
- **修一个真实缺陷**：`promotion.sh` 在 `ahead=0` 早退时把脏工作区判据吞掉了，导致脏工作区也能「通过」。已修并补回归断言固定该行为。
- **体积如实记录**：`env-promotion` 摊平 ≈**8.1k** token（三份方法论，比执行型 skill 重，已是下限），`parallel-work` ≈5.3k，`eng-doc-system` 44.6k → **45.1k**；README 与跨工具矩阵同步。常驻式通道仍不建议装 `eng-doc-system`。
- **验证**：`verify.sh` 0 错误 0 警告；每个提交单独检出后 `verify.sh` + `init_doc_system` + `verify_doc_system` 均 0（三个提交可独立 bisect）；install 73 / portable 49 / release 45 / push-main 19 / changelog / version-claim / parallel-work 9 / env-promotion 30 全过。

## [repo-v1.1.26] - 2026-12-06

- 新增 `release-meta.yml`：CHANGELOG 结构校验 + 打 tag 自动建 Release，两个发版元数据缺口一起补；并补上 `repo-v1.0.1` 缺失的 CHANGELOG 条目。

- **新增 `scripts/verify-changelog.py`**：把「CHANGELOG 机器可读」从建议变成门禁。校验六件事——标题必须是严格的 `## [repo-vX.Y.Z] - YYYY-MM-DD`、条目必须倒序、tag 不可重复、日期必须真实存在（`2026-02-30` 这种格式合法但日历上不存在的日子也要抓）、每条至少一个 `^[-*] ` 条目（否则 `release.sh` 的 `derive_msg()` 会派生出空消息）、tag 与条目双向一一对应。理由很直接：Release 正文和 tag 消息都从 CHANGELOG 派生，**标题写坏时派生逻辑静默取空、不报任何错**，这正是本仓库反复修的那类失效。
- **修一个真实缺口**：校验器一上线就报 `repo-v1.0.1` 有 tag 却没有 CHANGELOG 条目——这个 tag 从 12-02 起就一直无法追溯。已按该提交（`1814b31`，`verify.sh` 改用 `ast.parse` 避免 `__pycache__` 污染）补写条目。**不是补 tag，是补记录**。
- **历史特例被显式建模**：`v1.1.7/8/9` 有条目但从未打 tag（内容并入 `v1.1.10`）。校验器要求这类条目必须在正文里用引用行申明原因，否则报错——把"故意不打"和"忘了打"区分开，两者不能都叫沉默。
- **新增 `scripts/test-changelog.sh`（13 项回归）**：只测「合法文件通过」等于没测——恒返回 0 的校验器也能全绿。所以每一项都从合法样本出发注入一种具体错误，断言必须变红且指向正确原因：缺方括号、日期不存在、顺序颠倒、条目重复、无 bullet、`--tag` 缺条目、参数错误须 rc=2、文件不存在须 rc=2；再加一对互补用例守住发版时序边界——**最新条目无 tag 放行**（否则想过校验得先有 tag、有 tag 才是发版本身，流程死锁）、**旧条目无 tag 仍报错**（否则 `v1.1.7` 那种真漏打也被一起赦免）。
- **顺手修掉校验器自己的一个设计错误**：初版无论传什么文件都去 `git tag` 比对，导致任何自测样本都因缺 20 多个 tag 而全红，校验器等于无法被单测。改为**显式传文件时不比对仓库 tag**，并补一条反向用例——在假仓库里造一个无对应条目的 tag，断言它必须被抓，证明仓库模式下的检查真生效、不是恒真。
- **新增 `.github/workflows/release-meta.yml`**：两个 job。`changelog` 在 push / PR 上跑校验器自测 + 结构校验；`release` 仅在 `refs/tags/repo-v*` 上运行，从 CHANGELOG 提取本章节正文建 Release，**已存在则只更新正文**（与 `release.sh` 同一条幂等哲学：重跑必须收敛，不报 `already exists`）。
- **不并入 `verify.yml`，刻意分开**：建 Release 需要 `contents: write`，而 `verify.yml` 是「红灯即打回」的纯读门禁。让校验 job 同时具备写权限，等于给它改仓库的能力。现在 `verify.sh` 反向断言**两份工作流的权限必须各就各位**——`release-meta.yml` 有写权限、`verify.yml` 保持只读，任一偏离都红。
- **为什么这件事值得单独一个 workflow**：此前 25 个 Release 全靠手工建（`release.sh` 只管 tag，`push-main.sh` 只管分支，两者都不建 Release），漏一次就断一代。这次 v1.1.25 的 Release 就是手工补的——正好说明缺口真实存在。
- **验证**：`verify.sh` 0 错误 0 警告；`test-changelog.sh` **13/13** 通过；两份 workflow 经 pyyaml 解析，job 与权限符合预期；正文提取逻辑用 `repo-v1.1.25` 本地预演，取到 2243 字节、首末行正确。

## [repo-v1.1.25] - 2026-12-06

- 新增 `README.en.md` 英文摘要（对外传播），并把英文版纳入 `verify.sh` 的导航版本门禁。

- **新增 `README.en.md`**：此前 ROADMAP 列着"英文 README 摘要"但一直没做，仓库对外只有中文入口。新文件覆盖三件事——是什么（可复用 AI skill 能力包，非框架非业务代码）、装到哪（`--host` 全家桶 + 通用 `.agents/skills` 一份服务四家）、哪些宿主**真的**可用（按 ✅客户端自证 / ⚠️装了但未验成 / 📄仅文档 三档标注，不把"支持 8 家"写成一句漂亮话）。
- **英文版不另立真源**：定位为摘要，能力与宿主结论**对齐中文版**，方法论细节一律指回中文文档，开头明写"full documentation is in Chinese and is the single source of truth"。避免英文版自成一套、日后双线漂移。
- **`verify.sh` 的导航版本门禁扩到第三个文件**：原只查 `AGENTS.md` / `README.md`，而 `README.en.md` 同样写了三个 skill 的版本号——不纳入就是典型的**静默漂移**（升版后英文版停在旧号，无任何报错，正是本仓库反复修的那类 bug）。反向验证：把英文版 `eng-doc-system` 改成 `9.9.9`，`verify.sh` 准确报 `✗ … 但 VERSION=1.12.1` 且 `rc=1`；改回后立即全绿，确认不是恒真断言。
- **中文 README 增语言切换行**：首段下加"**中文（本页，完整版）** · [English summary](./README.en.md)"，并在仓库结构树与"文档导航"表各补一行，避免新文件成为孤儿。
- **`AGENTS.md` §7 文档导航补一行**：明确"改能力或宿主结论时两版同步"，把同步义务写在 agent 会读的地方，而不是只靠约定。
- **EN 版写作口径**：刻意区分"路径断言通过 ≠ 客户端能用"（v1.1.23 那个 `--host codex` 静默失效的教训），并把 `portable.sh` 单文件导出的边界如实写出——模板丢占位符语义、脚本成死代码、`eng-doc-system` 摊平约 43k token 不适合常驻式宿主。
- **验证**：`verify.sh` 0 错误 0 警告（导航版本检查 9 项 = 3 文件 × 3 skill 全绿）；`README.en.md` 内 12 个相对链接逐个存在性校验通过；版本号三处与 `VERSION` 对齐。

## [repo-v1.1.24] - 2026-12-06

- 新增 `docs/8家实测清单.md`：8 家宿主按「客户端实测 / 落点实测 / 仅文档」分级，逐家写明实际看到的输出与阻断原因。
- **新增 `docs/8家实测清单.md`**：把"支持 8 家"从声明推进到证据。每家的"实测结果"列写**实际观测到的输出**，不是判断——例如 Gemini CLI 的 `code-review [Enabled]` + `Location:` 实路径、Copilot 的 `.github` 优先、Trae CN 装到无人读目录。
- **实测进度：2/8 做到客户端自证**（Gemini CLI 0.46.0、GitHub Copilot 1.0.121）。两家都是"用 `install.sh` 装 → 客户端自己列出 → 名称/描述/路径都对"的完整闭环。**不把"目录里有文件"算成"能用"**。
- **Codex / Claude Code 已装好但未验成**（`codex 0.174.0`、`claude 2.1.337`）：它们只在认证会话里暴露 skill 列表。已试路径与报错原文都记入清单——`codex exec` 无凭证、`--oss` 缺本地 provider、`doctor` 不报 skill 发现；`claude -p "/skills"` 报环境不支持、`-p --debug` 直接 `Not logged in`。**标为"装好了但没验成"，不是"不支持"**。
- **矩阵文档修正三处与实测冲突的表述**：① 原写"`name` 含大写 / 与目录名不符 / `description` 超 1024 会被静默跳过"——Gemini 0.46.0 **三项全部照常加载**，1100 字符描述原样输出未截断，改为实测记录（`verify.sh` 门禁保留：合规是跨家通用的下界，不赌哪家宽松）；② 补 Copilot 实测的目录优先级（`.github` > `.agents` > `.claude`，同名只列一次）；③ 补 Gemini 的信任机制坑——**项目未受信任时整批项目级 skill 被跳过，只打一行 `Skipping project agents due to untrusted folder`**，用户极易误判为安装失败。
- **清单结构重做**：原第六节标题写"其余 2 家"却列了 6 行、且把已装的 Claude Code/Codex/Copilot 标成"未装"，改为"全部 8 家落点断言覆盖"，并明确一句关键区分：**落点断言通过 ≠ 客户端能用**（这正是 v1.1.23 那个 `--host codex` bug 的教训——当时断言全绿，路径本身却是错的）。
- 修正结论表两处数字错误：家数由"3 家"改为实际的"2 家"；`code-review` 描述字数由误写的 108 改为真实的 82。
- **验证**：`verify.sh` 0 错误 0 警告；install 73 / portable 49 全过。

## [repo-v1.1.23] - 2026-12-06

- 修正 `--host codex` 静默失效（Codex 只读 `.agents/skills`）；新增 `--host trae` 与通用路径 `--host agents`；新增 `docs/跨工具适配矩阵.md`。
- **修一个静默失效的真 bug**：`--host codex` 此前指向 `.codex/skills`，而 Codex 只扫描 `.agents/skills`——装进去不生效，且没有任何报错。

- **`install.sh` 修正 codex 落点**：用户级 `~/.codex/skills` → `~/.agents/skills`，项目级 `.codex/skills` → `.agents/skills`。依据是 Codex 官方文档列出的全部发现路径：`$CWD/.agents/skills`、`$CWD/../.agents/skills`、`$REPO_ROOT/.agents/skills`、`$HOME/.agents/skills`、`/etc/codex/skills`——**其中没有 `.codex/skills`**。早先按目录名"看起来对称"做了映射，属于想当然。
- **新增 `--host trae`**：项目级 `.trae/skills`、用户级 `~/.trae/skills`（Trae CN 国内版为 `~/.trae-cn/skills`）。此前声明支持 Trae 但脚本没有对应宿主。宿主数 7 → 8。
- **新增 `--host agents` 通用共享路径**：`.agents/skills` 被 Codex、Cursor、Gemini CLI、GitHub Copilot **四家官方文档同时**列为发现路径（Cursor 更把它当作两个界面唯一共读目录，Gemini CLI 明确 `.agents/skills` 在同层级优先于 `.gemini/skills`）。装一份即服务四家。`agents` **不放进 `--host all`**——`all` 已通过 `codex` 覆盖同一目录，再列一次会重复装同一路径两遍。
- **新增 `docs/跨工具适配矩阵.md`**：把"支持 N 家宿主"从声明变成逐项可查证。含三层区分（标准本体 / 发现路径 / 本仓库工具链）、逐宿主项目级与用户级路径、各家特有的静默失效坑、`AGENTS.md` 支持差异（"支持"≠"默认读"，Claude Code 有 `CLAUDE.md` 就跳过、Gemini CLI 默认行为随版本变）、体积红线、以及**每条结论的官方来源**。
- **区分验证状态，不把查证说成实测**：矩阵给每条标 `✅实测`（本机跑过、有断言覆盖）或 `📄文档`（仅依据官方文档）。落点正确性已实测；"客户端确实加载并触发"未逐家装真实 IDE 验证，矩阵明写这一点而非含糊带过。
- **修正 README 的错误表述**：原文"Cursor 不读 `SKILL.md`，它读 `.cursor/rules/*.mdc`"**是错的**——Cursor 自 2.4 起原生支持 `SKILL.md`，`--host cursor` 走 skills 通道无需转换。改为"两套机制并存"对照表：skills 按需加载用于多步流程，rules 常驻用于短约束。`--format cursor` 降级为"想当常驻规则时的补充选项"，不再暗示它是唯一通道。
- **`verify.sh` 新增三道一致性门禁**：① 矩阵提到的每个 `--host` 值都必须被 `install.sh` 认识（防止文档列了不存在的宿主）；② `codex` 落点必须是 `.agents/skills`（**反向断言**，防止以后有人凭"看起来对称"改回 `.codex`）；③ 矩阵必须标注验证状态（防止只说"支持"、不说验到什么程度）。
- **`AGENTS.md` 新增第 7 步纪律**：改动任何宿主落点必须同步三处——`install.sh` 的 `dest_root()`、`test-install.sh` 的落点断言、矩阵对照表。三处不一致等于自造双真源，而**装错目录是静默失效**。
- **回归从 63 项扩到 73 项**：新增 codex 落 `.agents` 且不建 `.codex`、trae 落点、`--host agents` 记 `host=agents`、`--host all` 不再产生 `.codex/skills` 等断言。
- **反向验证（确认断言不是恒真）**：故意把 codex 改回 `.codex` → `test-install.sh` 同时红 5 条、`verify.sh` 红 1 条（"codex 落点不是 .agents/skills"）；改回后立即恢复全绿。
- **验证**：`verify.sh` 0 错误 0 警告；六套回归 73+49+45+19+版本抢占+端口全过。
- **未做**：未在 8 家真实客户端里逐个确认"新开会话后 skill 被列出并触发"——那需要逐家装 IDE 并取证，矩阵已如实标注为未实测。

## [repo-v1.1.22] - 2026-12-06

- Cursor 也能用了：`./scripts/portable.sh all --format cursor` 导出 `.cursor/rules/*.mdc`。
- **`portable.sh` 新增 `--format cursor`**：产出 `.mdc` 规则**目录**（不是单文件）。三条依据都来自官方规范，写错会静默失效：① 扩展名必须是 `.mdc`——`.cursor/rules/` 下的普通 `.md` 会被 Cursor **静默忽略**、无任何报错；② 单条规则官方建议 ≤500 行，故**按主题拆分**（主体 + 每个 reference 各一条），`eng-doc-system` 整体导出会到 500+ 行，拆后最大 341 行；③ frontmatter 三字段决定触发方式，默认产出「有 description、无 globs、alwaysApply:false」= 智能判断，显式 `--globs` 才切按文件匹配。
- **新增 `--globs` 参数**：只对 `--format cursor` 生效；用在其他格式直接 rc=2 并说明原因（静默忽略会让用户以为规则按文件生效了，实际仍是智能判断）。
- **导出目录附 README**：说明怎么装（`cp *.mdc <项目>/.cursor/rules/`）、怎么验证生效、哪些资源未内联。用 `--globs` 或不加，README 会分别解释当前是哪一种触发模式。
- 回归从 33 项扩到 **49 项**，新增三组断言：规则文件里不得出现 `.md`（否则被静默忽略）、全部 `.mdc` frontmatter 必须被 pyyaml 解析且字段合规、没有任何一条超 500 行。另做反向验证：故意造 707 行的 reference，确认超行检测会 `✗` 且 `rc=1`（否则该检查等于恒真）。
- **验证**：`verify.sh` 0 错误 0 警告；五套回归 45+63+19+**49**+抢占全过。
- **未做**：Cursor 的 `alwaysApply: true` 不提供开关——每条常驻规则都在消耗每次对话的上下文，官方也建议控制在极短行数，交给用户按需手改更合适。

## [repo-v1.1.21] - 2026-12-06

**跨工具可移植：从"只装 WorkBuddy/Trae"变成真正能在各家 AI 助手上跑。**

skill 本体本就符合 Agent Skills 开放标准（`name` / `description` 必填、渐进式披露三层、脚本零第三方依赖），真正的绑定只发生在仓库工具链这一层。本次逐项解开：

- 一条命令装到各家助手：`./scripts/install.sh all --host all`。
- **`install.sh` 支持 `--host`**：`workbuddy`（默认，向后兼容）| `claude` | `codex` | `cursor` | `gemini` | `copilot` | `windsurf` | `all`，映射各家用户级与项目级目录；新增 `--list-hosts` 查看落点。未知/空宿主在动文件系统前以 rc=2 拒绝。`.install.json` 增加 `host` 字段，副本可自证来源。回归从 23 项扩到 63 项（每断言组独立临时 HOME，否则"不该污染"的断言会被前序安装顶成假红）。
- **frontmatter 版本迁到 `metadata.version`**：开放标准只定义 `name` / `description` 两个必填项，`version` / `agent_created` 属扩展字段，放 `metadata` 下宿主原样保留，写顶层可能被严格校验器判非法。`verify.sh` 双读兼容（顶层回落 `metadata`、行内式也认），老副本不受影响。**不两处都写**——双真源必漂移。
- **`verify.sh` 新增标准合规门禁**：`name` 必须 kebab-case 且 ≤64 字符；`description` ≤1024 字符。超限会被宿主静默截断、触发精度下降却不报错。
- **新增 `scripts/portable.sh` 单文件导出器**：把 skill 摊平成单文件 Markdown，供不认目录结构的宿主（Windsurf `.windsurfrules`、Copilot instructions 等常驻式通道）。references 内联自动降级标题（跳过围栏代码块内的 `#`）、附录明写未内联的 assets/scripts（不假装"全都在里面"）、`--max-chars` 超限 rc=1 并解释后果。
- **实测体积边界**：`code-review` ≈5.1k token、`release-ops` ≈5.2k、`eng-doc-system` ≈**42.8k**。故后者不适合常驻式宿主——这是"常驻 vs 按需加载不可兼得"的取舍，已在 README 写明而非回避。
- **文档同步**：README 安装章节改为多宿主用法 + 导出说明与体积表；`docs/新增-skill-规范.md` frontmatter 模板改写并明确禁止双写版本；AGENTS.md §5/§6 补 `metadata.version` 与 `portable.sh` 两项 DoD。
- **验证**：`verify.sh` 0 错误 0 警告；五套回归 45+63+19+33+全过；端到端 init+verify 0 错误；真实链路实测"装到 claude → `.install.json` host=claude → 导出成文"。
- **顺手修正**：根 CHANGELOG 的 v1.1.19 / v1.1.20 条目顺序恢复为倒序（此前 1.1.19 排在 1.1.20 之前，与"按 tag 倒序"的自述不符）。

## [repo-v1.1.20] - 2026-12-06

GitHub 推广阶段一落地（承接 repo-v1.1.19 规划，纯仓库/文档改动，skill 版本不动）。

- 仓库元数据：description / 10 个 topics / issues + discussions 全部配置生效。
- 19 个历史 tag 全部转成 GitHub Release（`--notes-from-tag`，发布历史可见）；标签体系、3 类 Issue 模板与 PR 模板就位。
- Roadmap issue [#1](https://github.com/PengCheng-H/yunbian/issues/1) 发布，开放社区投票与认领。
- 示例资产 [yunbian-demo](https://github.com/PengCheng-H/yunbian-demo) 上线：用 `eng-doc-system 1.12.0` 真实生成的 70 文件完整骨架；主 README 顶部挂 demo 链接、文档导航补 roadmap issue 入口。

## [repo-v1.1.19] - 2026-12-06

按《芸编-发展与推广规划》的推荐方案逐条执行：补推广门面、修内容真问题、从 1 个 skill 扩到 3 个。

- **`eng-doc-system` 升至 1.12.0**：新增 `assets/doc-kit/docsite/`（VitePress / MkDocs 可执行配置骨架）与 `references/troubleshooting.md`（按症状的 verify 红灯排查手册）；`description` 从 400+ 字压到约 120 字，`SKILL.md` 173 → 147 行回到自身 150 行上限内。三处版本同步，导航版本一致性检查全绿。
- **新增 skill `release-ops` 1.0.0**：从本仓库 `release.sh` / `push-main.sh` / `version-claim.sh` 的真实踩坑抽取，含幂等发版、补推分支、CAS 占号三个可移植脚本骨架与回滚/灰度/版本语义方法论；被 WORKFLOW S6.5 引用。
- **新增 skill `code-review` 1.0.0**：补 G3/G7 门禁"有人确认但没规定怎么审"的缺口，含 A/B/C 分级、四层可执行触角、审查留痕与门禁意见模板；被 WORKFLOW S3/S7 引用。与 S10-R 跨版本审查互补不重叠。
- **推广门面**：补 `LICENSE`(MIT)、`CONTRIBUTING.md`、`CODE_OF_CONDUCT.md`、`SECURITY.md`、`ROADMAP.md`、三类 Issue 模板与 PR 模板；修正 README 的"15 类文档/版本中心重复"为 16 类，README 与 AGENTS.md 完成三 skill 导航与版本标注。
- **验证**：`verify.sh` 0 错误 0 警告；三套回归 45+23+19 全过；端到端 init+verify 0 错误、0 孤儿、docsite 三文件生成正常；新增脚本均通过 bash -n。

## [repo-v1.1.18] - 2026-12-06

- **新增 `scripts/push-main.sh`**：发版后补推 main 分支。release.sh 只推 tag、不推分支，repo-v1.1.17 发版后 origin/main 落后一个提交，靠手工补推。本脚本幂等、绝不 force push、远端领先或分叉时报错不推、推完校验远端指向本地 HEAD，支持 `--dry-run` / `--remote` / `--branch`。
- 配套 `scripts/test-push-main.sh`（19 项回归：首次推送、幂等、快进、dry-run、远端有新提交、分叉保护、参数防护）并接入 CI；README 发版章节与 AGENTS.md 常用命令、DoD 同步表均补上"发版后推 main"这一步。
- 纯仓库工具改动，未触碰 `skills/`，`eng-doc-system` 版本保持 1.11.3。

## [repo-v1.1.17] - 2026-12-06

- 仓库级 `AGENTS.md` 补「改动分级与变更同步清单（DoD）」：新增发版判断决策树、A/B/C 三级验收范围与逐条核对的同步表，原「文档导航」「常见反例」节顺延为第 7、8 节。
- tag↔版本对照继续以本 `CHANGELOG.md` 为唯一真源，文档导航补一行指向它，不另建对照表，避免双真源漂移。
- 本次为纯治理文档改动，未触碰 `skills/`，`eng-doc-system` 版本保持 1.11.3（三处版本同步与 install 不适用）。

## [repo-v1.1.16] - 2026-12-06

- `verify.sh` 新增「导航文档版本一致性」检查：`AGENTS.md` / `README.md` 标注的 skill 版本
  必须与 `VERSION` 一致，堵住 1.11.1 → 1.11.2 升版时手工同步漏更新的缺口（eng-doc-system 1.11.3）。
- 仓库由浅克隆补全为完整历史：`is-shallow-repository` true → false，可见提交 1 → 17，
  `release.sh --at <rev>` 现在可以指定历史提交。纯本地历史补全，未推送、未改任何提交或 tag。

## [repo-v1.1.15] - 2026-12-06

### 修复
- **`eng-doc-system` 1.11.1 → 1.11.2：`init --name ""` 静默生成空标题**（细节见 skill 的 `CHANGELOG.md`）。显式空值返回 2，未传仍回退目录名，传入值首尾空白 strip。
- **仓库侧 `install.sh` 两个缺陷**：
  - ① **`--project ""` 静默装到全局**：`[ -n "$PROJECT" ]` 把空串当「没给」，装进 `~/.workbuddy/skills` 且 rc=0。用户以为装进项目，实际污染用户级目录。
  - ② **`$name（` 触发 set -u unbound variable**：全角括号被吞进变量名，错误信息打不出来、rc 从 2 变 1。改 `${name}`。
- **`release.sh -m ""`**（上一轮修复，同批收录）：空消息静默回退到 CHANGELOG 推导并照常打 tag 推送。现在 `-m`/`--at`/`--remote` 空值及纯空白一律 rc=2。

### 共同教训：空值不等于「未传」
三个脚本踩的是同一个坑——**把「显式给了空值」当成「没给」**，然后走了另一条看似正常的路径：

| 脚本 | 空值 | 静默走了哪条路 | 后果 |
|---|---|---|---|
| `release.sh` | `-m ""` | 从 CHANGELOG 推导消息 | 打出的 tag 消息不是用户指定的，rc=0 |
| `install.sh` | `--project ""` | 装到用户级目录 | 污染全局 skills，rc=0 |
| `init_doc_system.py` | `--name ""` | 标题留空 | 生成的文档断尾，rc=0 |

判据：区分「未传」（变量为 None/默认值）与「显式传空」（变量为空串），前者回退、后者拒绝。**用法错误必须在动仓库/文件系统之前返回 rc=2**，不能等到后面变成状态错误（rc=1）或干脆成功。

### 一个反复踩的 shell 陷阱
`case "$v" in ''|*[![:space:]]*) …` 里的 `''` 会把空串直接放行——想拒绝「空串 + 纯空白」必须把空串单独列成报错分支，不能和「含非空白字符」写在一个 `|` 里。本轮在 `install.sh` 上先写错、测试抓出来后修正。

### 配套
- 新增 `scripts/test-install.sh`（23 条断言，临时 HOME 隔离，不碰真实 `~/.workbuddy`）
- `test-release.sh` 34 → 45 条；`verify.sh` 增加「CI 必须调用 test-install.sh」门禁
- CI 新增「安装脚本回归」步骤
- 同步 `AGENTS.md` / `README.md` 版本号（上次升 1.11.1 时漏更新，这次一并补上；**补 CI 断言防漂移**属于 P1，本批未做）

### 回归基线
`verify.sh` 0 错误 0 警告；`test-install.sh` 23/23；`test-release.sh` 45/45；`test-version-claim.sh` 全通过；完整 CI 序列本地 rc=0；四模式 full/lite × ui yes/no 均 rc=0、零悬空零断链。

## [repo-v1.1.14] - 2026-12-04

### 修复
- **`eng-doc-system` 1.11.0 → 1.11.1：四个"静默失效"的地方**（细节见 skill 的 `CHANGELOG.md`）。共同特征是**出错时不报错，而是给出一个看起来正常的结果**：
  - ① **`--force` 覆盖前不备份（数据丢失级）**：`verify` 提示"缺台账就重跑 init --force"，工具让人做的事自己却没兜住——半年填的 `context.md`/`changelog.md` 直接没了，没提示没回收站。现在一律快照到 `.doc-system-backup-<时间戳>/` 并附 `RESTORE.md`；且**只备份内容真会变的文件**（`_render()` 逐份比对，95 → 7），否则备份目录塞满副本反而看不出哪些真被改过。
  - ② **`verify` 漏检反引号引用（假阴性）**：文档里绝大多数交叉引用是 `` `design/03.md` `` 而非 `[文字](路径)`，原实现只查后者，于是**文档指向空气、工具报 0 错误**。
  - ③ **4 处指向不存在文件的悬空引用**：`adoption/00-接入盘点.md.tpl` 与 `references/adoption.md` 写死了 doc-kit 从不生成的 `design/02`/`design/03`。
  - ④ **版本漂移只说"该迁移了"，不说缺什么**：现在按模板树反推应有产物并列缺失文件。**从模板树反推，不解析 CHANGELOG**——CHANGELOG 是散文，解析会静默失效，那正是本条要修的病。

### 关键教训：报几百条的警告等于没有警告
② 这一条收了三次才收对，每次都是"误报淹没真信号"：

| 轮次 | 在 gondola 上的结果 | 根因 | 对策 |
|---|---|---|---|
| 初版 | **663 条**「`store/cart.ts` 不存在」 | `context.md` 对源码模块的正常引用，基准是 `miniprogram/src/` | 只查文档类扩展名 |
| 二版 | **430 条**，真问题仅 16 条 | `frontend/` 下 128 份发布说明**构建产物副本**（410 条）+ `.trae/` 外部工具目录（4 条） | 遍历范围收窄到 `docs/` + 根目录约定文件 |
| 三版 | **16 条，全部为真** | — | 补 `docs/` 解析基准 + 全仓后缀索引兜底 |

判据必须四条同时成立，缺一条就退化成误报机器：只查文档扩展名、只遍历文档体系、多基准解析（含 `docs/`）、源码树存在即放过。**遍历范围本身就是判据的一部分**——这条以前没写下来，才导致同一个错犯了两次。

### 配套
- `verify.sh` 51 → **56 条断言**，新增：`--force` 备份可恢复 / 非 force 不备份 / 反引号悬空被抓 / 源码树引用不误报 / 版本漂移列清单
- CI 新增「引用检查与版本漂移验证」步骤；两条新断言**正反两向均实测**（注入缺陷→红，还原→绿）
- 回归：`verify.sh` **56 条 0 错误 0 警告**；四模式 full/lite × ui yes/no 均 `rc=0`、零悬空、零断链；完整 CI 序列本地 rc=0

### 真实项目校验
- **gondola**（在审查中的真实小程序项目）：430 → **16 条**，逐条核实全部为真问题（`report/*.csv` 从未产出、`.trae/documents/*` 残留、`planned/` 里指向 `implemented/` 的文件、`member_level.rs` 后端不存在）
- 同轮给 gondola 补了 `docs/audit/01-审查台账.md`（4 行历史锚点从既有 11 份报告反推，含回填说明）与跨版本基线（127 行），使 S10-R 的触发信号不再静默失效

## [repo-v1.1.13] - 2026-12-04

### 修复
- **CI 第一次跑「版本号抢占验证」就红灯（`repo-v1.1.12` 推送后暴露）**：该步骤是 1.9.0 引入的，但 1.9.0 一直未提交，所以这段脚本**第一次进 CI 就炸了两个错**——
  - ① 漏了 `mkdir -p "$TMP/gen"`：`init` 要求目标目录已存在（1.7.1 的危险路径防护，防止把骨架写进拼错的路径），于是直接报 `target is not a directory`。
  - ② `claim v2.1.0` 排在了 `git tag v2.1.0` **之后**：claim 检测到本地已存在同名 tag 而退出 1，子 shell 把非零码带回父 shell，`set -e` 直接杀掉整个 step——**报错信息指不到真正的原因**。
  - **根因不是这两个笔误，是"CI 里手工抄了一份 `verify.sh` 的副本"**。两份实现各改各的，必然漂移；而 CI 那份从未被执行过，漂移也无人发现。
  - 修法：把这段抽成 `scripts/test-version-claim.sh`，**`verify.sh` 与 CI 调同一份**。另加一条断言：CI 工作流里不得再出现 `version-claim.sh` 的手工副本（判定时先剔除 `test-version-claim.sh` 本身，否则"调用共用脚本"会被误判成副本）。
  - 同时补上了一个此前一直缺的检查：**本地跑完整 CI 步骤序列**（把 YAML 里每个 `run:` 块抽出来顺序执行）。此前只跑 `verify.sh`，CI 里那些独立步骤的 bug 本地完全看不见——这正是本次红灯能溜过去的原因。

### 说明
- `repo-v1.1.12` 已推送且指向 `480f66f`，按「只往前推、绝不移动已发布的 tag」的约定，本次修复另起 `repo-v1.1.13`。
- 回归：`verify.sh` **51 条断言 0 错误 0 警告**；`test-release.sh` 34/34；`test-version-claim.sh` 11/11；**本地 CI 全序列 rc=0**（12 个 `run:` 块）；四模式 full/lite × ui yes/no 均 `rc=0 err=0`。
- 反向验证：副本塞回 CI → 报红；删注册表导航行 / 开工必读口径 / CLAUDE.md 生成 / 「触角」/ S10-R → 各自报红；正例无误报。

## [repo-v1.1.12] - 2026-12-04

> 本次把 `eng-doc-system` **1.7.1 → 1.11.0** 四个版本一次带齐。1.8.0 / 1.9.0 / 1.10.0 此前已完成但**从未提交**（三次都停在"待用户确认提交"这一步），本条一并落地，避免版本号与 CHANGELOG 长期对不上。

- **eng-doc-system 1.7.1 → 1.11.0，四个版本一次带齐**：
  - 1.8.0 视觉资源目录：骨架对图形化项目此前是空的，补齐七个子目录与载体硬约束，新增 `--ui yes|no` 裁剪。
  - 1.9.0 版本号抢占：实测推翻"worktree 能解决抢 tag"，改用共享远端 + non-fast-forward 当 CAS。
  - 1.10.0 常驻上下文预算：消除「开工必读」四套互斥口径（实测差 8716 token），统一为两份，§8.2 瘦身至 32.8%。
  - 1.11.0 跨版本审查机制：补上单版本视角的盲区，新增 `S10-R` 分支、四类信号判据、触角与锚点。

### 新增：视觉与设计资源目录（eng-doc-system 1.8.0）
- **骨架对图形化项目是空的**：`init --mode full` 只建 15 个纯 Markdown 目录，一张图片、一个切图、一个图标都没有落点；而 `doc-system-map.md` 却声明了 `docs/assets/` 与 `docs/versions/assets/`，实际从未生成——**地图画了没修路**。
- 补 `docs/assets/README.md` 总纲 + 七个子目录占位（`design-src` / `reference` / `ui-demo` / `export` / `icons` / `fonts` / `mockups`，`export/` 再分 web·miniprogram·android·ios）+ `docs/versions/assets/`。
- **不只给目录名，还写硬约束**：小程序主包 ≤ 2MB、总包 ≤ 20MB、**不支持 SVG**；前端 `@1x/2x/3x`；Android 密度桶；iOS `@3x`；字体需授权与子集化。这些超了属构建失败级。
- **`--ui yes|no` 项目形态声明**：纯后端 / CLI / SDK 项目跑 full 会挂一条永远消不掉的"未生成 docs/assets/"警告。改成显式声明，`init` 新增 `--ui`，写进台账 `ui` 字段，`verify` 据此决定要不要管视觉这一块；`--ui no` 时整套视觉产物不生成且**完全不提醒**。
- 模板条件块加第二维 `{{#ui}}`/`{{#noui}}`，与 `{{#full}}`/`{{#lite}}` 正交且可嵌套；条件块解析器重写为**栈式逐行扫描**（原单遍正则遇嵌套会报"未闭合"）。

### 新增：版本号抢占（eng-doc-system 1.9.0）
- **实测推翻了"worktree 能解决抢 tag"这一普遍假设**（本次最关键的结论）：worktree **共享 `.git`**，因此 **refs 不隔离**——A 建的 tag，B 立刻可见，再建同名直接 `fatal: tag already exists`；stash 也共享。它真正隔离的只有工作区与索引。结论：**worktree 解决"改文件互相踩"，不解决"抢同一个版本号"**。
- **方案：把仲裁点放到共享远端，用 `git push` 的 non-fast-forward 当 CAS**——两个基于同一父提交的 claim 同时推送，先到者成功，后到者被拒，这就是标准 compare-and-swap，不需要任何锁服务。
- `docs/versions/registry.md` 七列台账 + `scripts/version-claim.sh`（`claim`/`next`/`land`/`release`/`check`/`list`/`worktree`）。**不碰工作区**：用临时 index 构造只改注册表一个文件的提交，未提交的改动完全不受影响。
- 状态 `claimed` / `landed` / `aborted`（**弃号永久作废不回收**，否则历史提交与 tag 会指向两个不同内容）；`vX.Y.Z` 与 `docs-vX.Y.Z` 两个正交号段。
- **真实设计缺陷（检索后才发现，已实测复现并修复）**：`land` 记录的是**当前 HEAD**，而文档写的顺序是「land → commit → tag」→ 注册表记成**改动之前**的提交。顺序改 **commit → land → tag**，`land` 加 `--at <提交>` 支持事后纠正。
- **断言可证伪性**：注入 `git push --force` 后原 8 条断言**全绿**——强推同样造成"一成一败 + 只剩一行"。补两条才区分：失败方必须收到**终态**拒绝（`已被占用` 且未打印 `抢占成功`）、注册表里留下的主题必须**精确等于**成功方主题（不能用子串）。

### 新增：常驻上下文预算（eng-doc-system 1.10.0）
- **消除「开工必读」的四套互斥口径（实测差 8716 token）**：同一份骨架，`WORKFLOW.md` 说两件、`AGENTS.md` 说三件、`SKILL.md` 说四件、`docs/README.md` 说五件，四处各不相同且没有任何一处说以谁为准——**违反了体系自己的第 1 条原则「唯一真源」**。统一为两份（`AGENTS.md` + `docs/context.md`），其余改为「按阶段查」并标"何时读"。
- **`AGENTS.md` §8.2 瘦身（41.6% → 32.8%，并消除双真源）**：§8.2 与 `registry.md` 几乎逐字重复，代价是双份——每次请求多带 1123 token，且改一处忘另一处就漂移。改为「`AGENTS.md` 只留规则 + 命令块 + 指路」。同时 §6 由三列压到两列，删掉信息量低于 token 成本的「说明」列。实测 **174 行 / 2701 token → 152 行 / 2545 token**。
- **三档 token 上限**（200 行 / 约 4000 token、context.md 约 1500 token、合计约 6000 token）。**行数挡不住膨胀**：实测塞 400 句废话后行数只到 154、token 却到 9648——表格与长句密度极高，两把尺子都要有。
- 新增 `CLAUDE.md` **入口指针**（Claude Code 只读 `CLAUDE.md` 不读 `AGENTS.md`，没有它整套规则根本不生效）；不复制任何规则——复制就有两份，必然漂移。
- `references/agent-rules.md` 新增「§九 会话边界与上下文开销」：三档体量上限、何时新开会话（**不用轮数当阈值**，按任务边界/门禁后/S6.5 后/S9 后/S10 后）、提示缓存为什么让门禁成为天然断点。

### 新增：跨版本审查机制（eng-doc-system 1.11.0）
- 整套工序此前只有**单版本视角**——G1 看需求、G3 看设计、G5 看就绪、CI 看红灯、G7 看能不能发，全部在回答"这次改动对不对、这个版本能不能发"。**没有一处回答"最近这一段累积下来腐化到哪了"**。于是六类问题在流程里没有任何发现机制：同类 bug 换个位置又出现、抽象层被一层层绕开、测试全绿但断言不住、依赖落后两个大版本、每版慢 3%、文档与代码温和漂移。共同特征是**每个版本单独看都合格，累积起来是腐化**。
- **定位为 `S10-R`（S10 的分支，不新增 S 编号）**：做成 S11 会打破"S0–S10 = 全部阶段"的心智模型，还要求所有既有项目改写流程文档。
- **触发判据四类 OR + 强制信号**：版本数（≥10 patch / ≥3 minor）、提交量（≥80）、代码增量（≥5000 行）、时间兜底（≥90 天）任一命中即触发；另加 P0 事故 / 高危 CVE / 核心模块负责人变更 / 存量接入完成 / ≥180 天五种**不等阈值**的强制信号。四类并联是因为单指标必被绕过（版本数被"一版塞很多改动"绕、提交量被 squash 绕、时间被"一直很忙"绕）。
- **触角（antenna）+ 不合格信号**：维度名对 agent 太抽象，写"安全"只会得到"未见异常"。触角必须写成可执行动作（grep 什么、跑什么命令、看哪个报告），**每条必配「不合格信号」判据**——只给动作不给判据，结论无法判定。
- **审查锚点**：台账每次记五个坐标（日期 / 版本范围 / `from-sha..to-sha` / 代码增量 / 结论），只追加不篡改。没有锚点就不存在"累积"。
- **三档深度**：快审 / 标准审 / 深审，可上调不可下调，下调必须写理由。
- **变异抽验**：覆盖率只证明代码被执行，不证明结果被检查。5 个变异注入核心模块，≥3 个存活即该模块测试无效。
- 新增 6 个文件（`references/audit-cycle.md` + 5 个模板），`audit/00-审查基线.md` 从 34 行扩到 100 行，另加依赖与供应链基线、性能基线、测试有效性体检三份累积型基线。

### 修复
- **CI 第一次跑「版本号抢占验证」就红灯（1.9.0 的代码从未在 CI 上跑过）**：该步骤是 1.9.0 引入的，但 1.9.0 一直未提交，所以这段脚本**第一次进 CI 就炸了两个错**——
  - ① 漏了 `mkdir -p "$TMP/gen"`：`init` 要求目标目录已存在（1.7.1 的危险路径防护，防止把骨架写进拼错的路径），于是直接报 `target is not a directory`。
  - ② `claim v2.1.0` 排在了 `git tag v2.1.0` **之后**：claim 检测到本地已存在同名 tag 而退出 1，子 shell 把非零码带回父 shell，`set -e` 直接杀掉整个 step——**报错信息指不到真正的原因**。
  - **根因不是这两个笔误，是"CI 里手工抄了一份 `verify.sh` 的副本"**。两份实现各改各的，必然漂移；而 CI 那份从未被执行过，漂移也无人发现。
  - 修法：把这段抽成 `scripts/test-version-claim.sh`，**`verify.sh` 与 CI 调同一份**。另加一条断言：CI 工作流里不得再出现 `version-claim.sh` 的手工副本（判定时先剔除 `test-version-claim.sh` 本身，否则"调用共用脚本"会被误判成副本）。
  - 同时补上了一个此前一直缺的检查：**本地跑完整 CI 步骤序列**（把 YAML 里每个 `run:` 块抽出来顺序执行）。此前只跑 `verify.sh`，CI 里那些独立步骤的 bug 本地完全看不见——这正是本次红灯能溜过去的原因。
- **校验表头认错会假阴性**（1.11.0）：第一版检查写成"扫描所有 `|` 开头的行，含「信号」和「阈值」就算有触发判据表"。把真表头 `| 信号 | 本项目阈值 |` 改成 `| X | Y |` 之后，数据行 `| 强制信号 | … 不等阈值，命中即触发 |` 同时含这两个词，检查照样通过——等于没检查。改为**靠「下一行是分隔行 `|---|`」认表头**。
- **浅克隆让累积量算不准且无任何警告**（1.11.0）：`grafted` / `--depth` 克隆下 `git rev-list --count` 与 `git diff --shortstat` 只数本地历史，数字偏小且不报错——判据基于它就永远不触发。`git merge-base --is-ancestor` 在浅克隆里遍历 tag 全返回非零并被 `2>/dev/null` 吞掉，结果打印 `0`，**看起来"没有新 tag"，实际是算不出来**。改用 `git tag --contains`（实测 v1.1.4 锚点返回 2），并要求跑前先 `git rev-parse --is-shallow-repository`。
- **lite 模式下指向不存在文件的引用无人发现**（1.11.0）：`audit/` 与 `config/` 属 lite 的 LITE_SKIP，但 `WORKFLOW.md` 用行内代码反引号引用它们——`degrade_links` 只处理 Markdown 链接，处理不到；`verify` 也不报断链。改为用 `{{#full}}/{{#lite}}` 分别写两种表述。
- **产物行整段被条件块包裹会误删存在的文件**（1.11.0）：S10-R 产物行原本整体包在 `{{#full}}` 里，lite 下把**确实生成了的** `design/06-性能基线.md`、`testing/03-测试有效性体检.md` 也一起删掉。拆成「design/06 + testing/03 无条件」+「config/06 仅 full」两段。
- **`grep -c` 匹配 0 返回 1**（1.9.0）：`set -e` 下让整段检查**静默中断**、输出停在中途却仍 `exit 0`——"看起来跑完并全绿"是最危险的假象。已 `|| true` 兜住。
- **AGENTS.md 里 `../docs/versions/registry.md` 是断链**（1.10.0）：AGENTS.md 在仓库根，`../docs/` 层级错。已改为 `docs/versions/registry.md`。
- **`§6` 加「说明」列反而涨了 208 token**（1.10.0）：压了 §8.2 却没瘦，因为 §6 新增列抵掉了。删掉信息量低的「说明」列（路径名本身已能表达），净减 208 token。

### 变更
- `verify_doc_system.py`：新增 `check_audit_ledger()`（检查项 9）、`check_assets()`（1.8.0）、`check_context_budget()`（1.10.0）、`check_registry()`（1.9.0）；三档 token 上限与 200 行阈值统一。
- 新增 `scripts/test-version-claim.sh`：**版本号抢占的行为契约测试独立成文件**，`verify.sh` 与 CI 共用同一份（见上方"修复"节）。11 条断言：注册表/脚本带出、bash 3.2 边界、并发一成一败、失败方终态拒绝、注册表只留一行、留下的是成功方、`--if-free` 顺延、land 顺序、land `--at` 不一致告警。
- `verify.sh` 断言由 8 条增至 **51 条**（新增视觉资源与 `--ui` 裁剪 10 条、版本号抢占 13 条、开工必读口径与 CLAUDE 指针 2 条、周期审查机制 3 条、CI 无手工副本 2 条，含**反向验证表头改坏能抓到**）。CI 同步新增「视觉资源目录验证」「版本号抢占验证」「周期审查机制验证」三个步骤（工作流 14 步）。
- 文档类数 14 → **16 类**（1.8.0 加视觉资源、1.11.0 加审查体系），同步 `SKILL.md` / README / doc-system-map / 两份使用指南。

### 说明
- **回归**：`verify.sh` **51 条断言 0 错误 0 警告**；`test-release.sh` 34/34；`test-version-claim.sh` 11/11；四模式（full/lite × ui yes/no）均 `rc=0 err=0`，警告 4/4/3/3 全部为预期（WORKFLOW 3 处 TODO + 注册表未登记 + 台账占位 sha/「待填」）。
- **本地跑完整 CI 步骤序列**：把 YAML 里 12 个 `run:` 块抽出来顺序执行，rc=0。**这是此前一直缺的检查**——只跑 `verify.sh` 的话，CI 里那些独立步骤的 bug 本地完全看不见。
- **反向验证**：改坏台账两张表的表头 → 两条都抓到；把「触角」「不合格信号」「变异」替换成同义词 → 三条都抓到；把副本塞回 CI 工作流 → 「CI 未复制版本号抢占的验证逻辑」那条报红。正例无误报。
- 遗留未决（未在本版处理）：`release.sh` / `install.sh` 的参数防护（实测 7 个问题，含 1 个数据丢失级）、`install.sh:69` 的 bash 3.2 变量边界缺陷。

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

## [repo-v1.0.1] - 2026-12-02

### 修复
- **`verify.sh` 改用 `ast.parse` 做语法检查**：此前在 skill 目录内直接编译 Python 脚本，会在被检查的目录里落下 `__pycache__/`，等于自检动作本身污染了它要检查的对象——`verify.sh` 报「0 错误」，却顺手往包里塞了垃圾文件。
  - 修法：改成 `ast.parse(source)` 只读源码、不产生字节码。回归测试随即断言 skill 目录里不出现 `__pycache__`。
  - 这条是后续所有「自检不得有副作用」约定的起点。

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
