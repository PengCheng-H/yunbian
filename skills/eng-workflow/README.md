# eng-workflow（研发流程管理师）

**研发流程管理师** · 一张工序表管全程：改代码要过哪几步、谁能签字、卡在哪。同时建立工程文档体系与人机协同交付流水线。**它也是任何「要改动仓库」的诉求的入口**——这是它和其他六个 skill 最不一样的地方。

## 解决什么

项目的文档问题通常不是「写得少」，而是**没有唯一真源、没有同步义务、没有 agent 边界**：同一事实写在三处、改代码忘了改文档、AI 每次会话都从零猜规矩。结果文档写得越多，越没人信。

本 skill 给每一类信息指定唯一真源、给每一次改动规定同步义务、给每一个 agent 动作划定边界。产物是与代码仓库共存的独立 `docs/` 目录，加上根目录的 `AGENTS.md`（agent 边界）与 `DEPLOYMENT.md`（变更管控）。

理论底座：Diátaxis 四象限、AGENTS.md 跨工具约定、docs-as-code、Keep a Changelog + SemVer、ADR。

## 什么时候用

**第一类：建体系**

- 给「代码写好了但没文档」的既有项目补一套规范文档
- 梳理存量项目的业务流程 / 代码功能 / 历史文档
- 建立 `AGENTS.md` / agent 边界 / 人机协作规则 / 版本中心
- 规定「界面怎么设计」「图表怎么画」/ 要求文档能在线阅读或沉淀到飞书、Notion

**第二类：任何要改动仓库内容的诉求（优先级最高）**

用户不会说「我要走工程流程」，他只会说「加个接口」「修个 bug」「把超时改成 30 秒」「加个环境变量」「改一下 CI」「更新 README」。这类话**看起来只是一次普通编辑，实际是一次要进仓库的变更**。

| 用户说的话 | 实际是 | 必须先做的事 |
|---|---|---|
| 加个接口 / 加个页面 / 加个功能 | A/B 级改动 | 抢占版本号 → 开分支 + worktree → 改 → 验证 → 合并 |
| 修个 bug / 改个报错 / 顺手优化 | A/B 级改动 | 同上；热修才走旁路 |
| 把超时改成 30 秒 / 调个参数 | A 级改动（可能影响行为） | 同上 + CHANGELOG 记录行为变化 |
| 加环境变量 / 改配置 / 改 CI / 升级依赖 | B 级改动，常被漏掉 | 同上 + 同步 `DEPLOYMENT.md` |
| 加数据库字段 / 改表结构 / 写迁移 | C 级改动 | 同上 + 数据字典与回滚方案 |
| 更新文档 / 改 README / 补注释 | 文档改动，同样进仓库 | 同上 + 真源不破 |

判断口径只有一句：**这次会话的产出会不会写进仓库？会，就命中本 skill。**

## 给什么

**骨架生成**：一条命令产出 `docs/` 16 类文档骨架 + `AGENTS.md` + `DEPLOYMENT.md` + 校验脚本 + **git 流程门禁 hook**（`pre-commit` 拦直提 main 与缺版本号，`pre-push` 拦未登记 tag）。

**十一份方法论**（`references/`）：

| 文件 | 内容 |
|---|---|
| `adoption.md` | 存量项目接入 A1–A5、判废四选项、代码反推五张表 |
| `pipeline.md` | 运行期工序 S0–S10 + S6.5、S10-R 周期审查、四道人门禁、DoR/DoD、热修旁路 |
| `audit-cycle.md` | 周期审查：六类单版本看不见的累积问题、OR 判据、锚点与增量算法（含浅克隆陷阱） |
| `doc-system-map.md` | 13 类文档职责、目录树、单一真源矩阵、命名规范 |
| `agent-rules.md` | AGENTS.md 八章要点、边界表、A/B/C 分级、会话边界与上下文开销 |
| `doc-templates.md` | PRD/Design/架构/测试/审查体系/版本/阻塞/配置/帮助手册各模板 |
| `visual-spec.md` | 令牌分层、组件九态、图表选型、无障碍硬指标 |
| `online-reading.md` | 内嵌 / VitePress / MkDocs 三方案对比 |
| `knowledge-base.md` | 飞书/Notion/语雀/Confluence 集成、权限坑、单向同步 |
| `troubleshooting.md` | verify 红灯排查：错误 vs 警告、孤儿文档、版本漂移、浅克隆 |
| `skills-integration.md` | 阶段技能注册、`auto`/`suggest`/`manual` 三种模式 |

## 上手

```bash
# 装到用户级（三选一）
/plugin install eng-workflow --marketplace PengCheng-H/yunbian   # Claude Code，一行装完
npx skills add PengCheng-H/yunbian
./scripts/install.sh eng-workflow --host workbuddy

# 在目标项目里初始化（full = 完整体系，lite = 精简）
python3 ~/.workbuddy/skills/eng-workflow/scripts/init_doc_system.py /path/to/project --name 你的项目名
```

生成后 `docs/` 里是**待填标记**而非空文件——每处标记都有归属，填不填、谁来填写清楚。

## 会话首次使用先自检

副本是静态的，加载时不比版本。先跑 `bash <skill目录>/scripts/skill_selfcheck.sh --quiet`：无输出（0）直接继续；退出 10 说明副本落后，转告用户后**继续用当前版本**（更新需用户执行 `install.sh` 并新开会话）。脚本只提示不改文件。

## 边界

**能做**：文档体系设计与生成、存量接入、工序编排、阶段技能调度、流程门禁安装、体量与上下文治理。

**不能做**：替项目做业务决策、定义具体审查标准（归 `code-review`）、定义分支提升线路（归 `env-promotion`）、执行发版（归 `release-ops`）。

## 注意

`description` 有 598 字符，是其他 skill 的 4 倍。因为触发面覆盖了「任何改动仓库的诉求」，这个长度是有意的——但它也意味着**每次会话 discovery 阶段都会多占一块上下文**。如果项目不需要这么宽的触发面，可以只装其他六个 skill。

## 许可

MIT，见仓库根 [LICENSE](../../LICENSE)。