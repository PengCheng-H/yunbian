# 芸编 Roadmap：候选 Skill 与优先级

> 这份路线图公开征集意见。欢迎在 Issue 里投票、补充场景、或认领实现。
> 原则：**不为加 skill 而加 skill**。候选进入目录前必须满足《新增-skill-规范》§1 的"可复用 + 有方法论 + 有模板脚本 + 有边界"至少两条。

---

## 架构边界（先定这条）

新 skill 与 `eng-doc-system` 必须职责分离，否则制造双真源：

- `eng-doc-system` 负责 **信息放哪、按什么工序走、何时门禁**（落点与编排）
- 新 skill 负责 **某一类活动具体怎么做**（执行方法）
- 连接方式：在 `docs/WORKFLOW.md` 对应阶段**引用**新 skill，不复制方法论进模板

---

## P0 · 立即（正在实现）

### `release-ops` — 工程发版操作
- **空白**：幂等发版、版本号、变更单、回滚决策、灰度
- **依据**：从本仓库 `release.sh` / `push-main.sh` 的真实踩坑直接抽取（tag 只推不推分支、remote 领先/分叉保护、并发抢号）
- **复用于**：任何要发版的仓库

### `code-review` — 代码审查方法
- **空白**：G3/G7 有"人确认"门禁，但没有"怎么审"——审查分级、清单、触角、留痕
- **依据**：补 S7 审查环节；`audit/` 是跨版本体检，两者互补不重叠
- **复用于**：所有走 PR 的团队

---

## P1 · 次之（欢迎投票）

| Skill | 解决的空白 | 与现有能力的关系 |
|-------|-----------|------------------|
| `incident-response` | 热修旁路只有原则，缺告警分级、值班、时间线、根因法、复盘模板、action item 追踪 | 接 pipeline 的热修通道 |
| `skill-forge` | 仓库有《新增-skill-规范》，可抽成"怎么设计一个好 skill"的元 skill | 元能力，契合仓库定位，吸引贡献者 |
| `test-strategy` | 变异抽验已嵌入，但测试分层设计、用例设计、覆盖率陷阱缺独立方法论 | 拆出并深化，由 WORKFLOW S4 引用 |

---

## P2 · 储备（需明确需求再启动）

| Skill | 解决的空白 |
|-------|-----------|
| `api-contract` | agent-rules 提到前后端契约但只是占位；补 OpenAPI 优先、契约测试、breaking change 检测 |
| `dependency-garden` | 基线只记录依赖现状，缺"怎么安全升级"：CVE 分级、批量升级、回归、回滚 |
| `brownfield-onboarding` | adoption 是"文档接入"，但"新 agent 如何读懂陌生代码库"是独立需求 |

---

## P3 · 观察（需求不明则停在 roadmap，不建目录）

| Skill | 说明 |
|-------|------|
| `migration-guide` | schema 变更的安全发布：expand-contract、双写、回填、校验、回滚 |
| `accessibility-audit` | visual-spec 有硬指标，缺独立 WCAG 审查流程 |

---

## 非 skill 的改进（同步进行）

- [x] 补 LICENSE / CONTRIBUTING / CODE_OF_CONDUCT / SECURITY
- [x] 批量把历史 tag 转成 GitHub Release
- [x] 建 Issue / PR 模板与标签体系
- [x] `yunbian-demo` 示例产物仓库（一眼看懂生成效果）
- [x] 英文 README 摘要（国际传播）—— `README.en.md`，只作摘要，细节以中文版为准
- [ ] README "30 秒理解"段与能力对照表
- [x] CHANGELOG 机器可读校验纳入 CI —— `scripts/verify-changelog.py` + `release-meta.yml`，同时打 tag 自动建 Release

---

## 如何投票 / 认领

在对应条目下评论：
- **投票**：说明你的使用场景与为什么需要它
- **认领**：说明你打算怎么实现、预计包含哪些产物
- **反对或合并建议**：说清理由——如果现有 skill 已能覆盖，这条就该删掉

维护者会据讨论结果调整优先级。**没有场景支撑的 skill 不会仅因票数高而进入 P0。**
