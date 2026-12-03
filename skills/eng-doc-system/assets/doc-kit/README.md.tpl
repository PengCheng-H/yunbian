# {{PROJECT_NAME}} 文档中心

本目录存放 `{{PROJECT_NAME}}` 的全部工程文档。文档与代码同仓、同 PR、同 tag；Markdown 是唯一真源，站点与知识库是生成物。

## ⭐ AI 助手必读

| 文档 | 内容 |
|------|------|
| [WORKFLOW.md](./WORKFLOW.md) | ★ 人机协同流水线：S0–S10 + S6.5 提交工序、四道人门禁 + CI、热修旁路、门禁留痕、双闭环 |
| [context.md](./context.md) | 当前实现状态快照：已完成/待办/关键决策 |
| [../AGENTS.md](../AGENTS.md) | 项目规范、agent 边界与协作规则 |
| [versions/README.md](./versions/README.md) | 版本目录索引与分工表 |

### 目录 ↔ 工序对应（按 [WORKFLOW.md](./WORKFLOW.md) 的 S 阶段查文档）

> 目录沿用主题编号，不按 S 编号物理重排（避免破坏历史链接）；下表给出每个工序阶段的产物落点。

| 工序阶段 | 产物目录 / 文件 |
|----------|----------------|
| S0 备忘录 | `note.md` |
| S1 澄清立项 | `context.md`、`blockers.md` |
| S2 PRD | `prd/` |
| S3 设计 | `design/`{{#full}}、`architecture/adr/`{{/full}} |
| S4 测试设计 | `testing/` |
| S5 计划 | `versions/planned/` |
| S6–S6.5 编码与提交 | 代码仓 + `AGENTS.md` + S6.5 commit/tag/push |
| S7 测试验收 | {{#full}}`audit/`{{/full}}{{#lite}}`testing/` 测试报告{{/lite}} |
| S8 部署 | `cicd/` + `DEPLOYMENT.md`（人工确认） |
| S9 归档 | `versions/implemented/`、`changelog.md`{{#full}}、`help/`{{/full}} |
| S10 回流复盘 | `blockers.md`、`AGENTS.md` 反例节{{#full}}、`audit/`{{/full}} |

## 文档导航

| 目录 | 内容 |
|------|------|
| [prd/](./prd/) | 产品需求文档（要做什么） |
| [design/](./design/) | 技术设计与专题方案（怎么做） |
| [architecture/](./architecture/) | {{#full}}架构与 ADR（关键取舍）{{/full}}{{#lite}}架构与关键取舍{{/lite}} |
| [testing/](./testing/) | 测试策略与分层 |
{{#full}}| [audit/](./audit/) | 审查/审计报告 |{{/full}}
{{#full}}| [config/](./config/) | 配置清单、多环境差异、开关 |{{/full}}
| [cicd/](./cicd/) | 流水线、发布与回滚 |
{{#full}}| [help/](./help/) | 内嵌帮助手册源（用户怎么用） |{{/full}}
| [versions/](./versions/) | 版本中心（已实现/规划/归档） |
| [adoption/00-接入盘点.md](./adoption/00-接入盘点.md) | 存量接入盘点（每个既有文档的去向都记在这里） |
| [blockers.md](./blockers.md) | 人工阻塞事项唯一权威清单 |
| [note.md](./note.md) | 未实现/待决/暂缓备忘录 |
| [changelog.md](./changelog.md) | 变更日志（最近 40 版） |
| [optimizations.md](./optimizations.md) | 优化/技术债 backlog |

## 阅读建议

1. **建立上下文**：先读 context.md + AGENTS.md，再按需查 versions/。
2. **产品/运营**：从 prd/README.md 开始。
3. **开发**：context.md → versions/implemented/（已实现功能）→ design/。
4. **规划**：note.md + versions/planned/ + design/版本路线图。
5. **测试**：PRD 各模块验收标准 + testing/。

## 维护铁律

1. 同一信息只写一处（见 versions/README.md 第〇节分工表），其余放链接。
2. 功能落地时按 AGENTS.md §8.1 DoD 同步对应文档并打 tag。
{{#full}}3. 用户可见变更须同步更新 help/；帮助讲"怎么用"，版本中心讲"改了什么"。{{/full}}{{#lite}}3. 用户可见变更须在项目内嵌帮助/说明文档同步用法（`docs/help/` 为 lite 未生成，按需自建）；版本中心讲"改了什么"。{{/lite}}
