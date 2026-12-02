# 仓库变更记录

记录本仓库的结构性变更与 skill 收录/版本变化。各 skill 的细节变更见其自身 `CHANGELOG.md`。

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
