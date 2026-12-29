# 新增 Skill 规范

> 本仓库定位是"多 skill 存放地"，不是单一 skill 的临时目录。新增前先读这份，保证后来人能维护、能复用。

---

## 一、什么该抽成 skill

满足以下两条以上再抽，否则只是一次性脚本或文档：

- **可复用**：至少两个项目/场景会用同一套做法。
- **有方法论**：不只是"复制几个文件"，而是包含判断标准（何时用、怎么选、什么算完成）。
- **有模板或脚本**：能直接落地的 `.tpl` / `.py` / `.sh`，不是纯讲道理。
- **有边界**：能用"能做/不能做"表说清。

反例：某个项目专用的配置、一次性的迁移脚本、纯知识科普（没有可执行产物）。

---

## 二、目录结构（强制）

```
skills/<skill-name>/
├── SKILL.md          # 必须：入口
├── VERSION           # 必须：1.2.0 换行结尾
├── CHANGELOG.md      # 必须：Keep a Changelog（仓库真源，不进分发包/安装副本）
├── references/       # 必须（至少 1 份）：方法论、决策依据、定制指南
├── assets/           # 可选：可复制模板（.tpl 保留占位符）
└── scripts/          # 可选：可执行脚本（须能在 Python 3.9+ / POSIX sh 下直接跑）
```

**自包含原则**：一个 skill 目录复制走就能独立工作，不 import 别的 skill 的文件。

---

## 三、SKILL.md 规范

```markdown
---
name: <kebab-case，与目录名一致，一旦发布不可改，≤64 字符>
description: <一句话说清"做什么 + 什么场景触发"，含触发关键词，≤1024 字符>
metadata:
  version: <与 VERSION 一致>
  agent_created: true
---

# <中文标题>

## Overview        # 这是什么、解决什么问题、理论底座
## When to Use     # 触发条件（用户会怎么说）
## Core Principles # 3–6 条不可违背的原则
## 文档/产物总览   # 表格：产物 → 落点 → 作用
## Workflow        # 分步骤操作流程（Step 1..N，每步：做什么、产物、验收）
## Bundled Resources # 每个文件一句说明
```

**硬要求**：
- `description` 必须包含用户可能说的原话关键词（否则不会被触发），且不超 1024 字符（开放标准上限，超了会被宿主截断）。
- `name` 与目录名一致；发布后改名 = 新 skill。只允许小写字母/数字/连字符，不含 `anthropic`、`claude` 等保留词。
- **版本写在 `metadata.version`，不写顶层 `version`**。理由：Agent Skills 已成为开放标准（agentskills.io），标准只定义 `name` / `description` 两个必填项，`version` 属扩展字段——放在 `metadata` 里宿主会原样保留，写在顶层则可能被严格校验器判为非法字段。

> **兼容旧写法**：1.12.1 之前的 skill 把 `version` 写在顶层，`scripts/verify.sh` 与 `skill_selfcheck.sh` 两种写法都认（顶层优先回落 `metadata`）。新 skill 一律用 `metadata.version`；**不要同时写两处**——双真源必然漂移，这正是本体系最反感的事。
- `SKILL.md` 控制在 150 行内；细节下沉到 `references/`。

---

## 四、references 怎么写

一份 reference 只回答一类问题，标题即结论：

| 好的写法 | 差的写法 |
|----------|----------|
| `pipeline.md` — 运行期工序编排 | `notes.md` — 一些想法 |
| `agent-rules.md` — AGENTS.md 八章模板 | `misc.md` — 杂项 |

每份结构建议：**为什么需要 → 核心表/图 → 怎么定制 → 常见反模式 → 检查清单**。

**禁止**：把模板正文粘进 reference（模板只在 `assets/`），否则改一处要改两处。

---

## 五、assets 模板规范

- 后缀统一 `.tpl`；生成时去掉后缀。
- 用 `{{PROJECT_NAME}}` 等大写占位符表示必填替换项。
- 用 `<!-- TODO: 说明 -->` 表示"生成后由人按项目填写"。
- **模板之间的相对链接必须闭合**：A 模板链接到 `./B.md`，就必须存在 `B.md.tpl`。否则生成即断链。
- 模板里不得出现具体项目名、真实路径、凭证。

---

## 六、scripts 规范

- Python：只用标准库；`python3 <script> --help` 能跑；错误走 `sys.stderr` 且返回码非 0。
- Shell：POSIX 兼容（macOS 自带 bash 3.2 也能跑），`set -euo pipefail`。
- 每个脚本在 `SKILL.md` 的 Bundled Resources 里有一句说明 + 调用示例。
- **必须可重复执行**：初始化脚本默认不覆盖已存在文件（除非显式 `--force`）。

---

## 七、版本与变更

| 改动 | 版本 | 说明 |
|------|------|------|
| 新增 reference / 模板 / 脚本 / 能力 | MINOR | 1.2.0 → 1.3.0 |
| 修正错字、补链接、改表述 | PATCH | 1.2.0 → 1.2.1 |
| 改目录结构、改 `name`、删模板、不兼容调整 | MAJOR | 1.2.0 → 2.0.0 |

三处必须同步：`VERSION`、`SKILL.md` frontmatter `version`、`CHANGELOG.md` 最新条目。

---

## 八、验收标准（提交前逐条过）

- [ ] `./scripts/verify.sh` 通过（结构 + frontmatter + 模板内部链接）
- [ ] 初始化到临时目录成功，`verify_doc_system.py` 无错误、无断链
- [ ] `SKILL.md` 有 Overview / When to Use / Core Principles / Workflow / Bundled Resources
- [ ] `VERSION` / frontmatter / CHANGELOG 三处版本一致
- [ ] 所有 `.tpl` 的相对链接目标都存在
- [ ] 模板中无具体项目名、真实路径、凭证
- [ ] 至少一份 reference 讲清"为什么这么做"，而不只是"怎么做"
- [ ] 仓库 `README.md` 的 skill 清单已加入新条目

---

## 九、从项目经验抽取的步骤

1. **找重复**：两个以上项目出现了同一套做法（文档结构、流程、脚本）。
2. **去业务**：把项目名、模块名、字段名替换成中性占位符；只保留机制。
3. **留证据**：把"为什么这么做"写成 reference 的原则与反模式（这是 skill 比模板值钱的地方）。
4. **做模板**：把可直接复制的部分拆成 `.tpl`，标注必填项与 TODO。
5. **做脚本**：把"每次都要手敲"的步骤自动化（初始化、校验、同步）。
6. **走验收**：按第八节逐条过，再提交。

> 判断标准：**别人拿到这个 skill，不看你的项目，也能在自己的项目里跑通**。
