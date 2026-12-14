# code-review（代码审查官）

**代码审查官** · 让「已确认」不再是一句口头承诺。把审查从签字画押变成**可执行的清单 + 触角 + 留痕**——审了什么、为什么放行，事后查得到。

## 解决什么

很多流程写了「必须有人确认」（如 G3 设计门、G7 发布门），却没写「确认前到底审什么、怎么留痕」。结果确认退化成走过场，漏审全靠运气。

本 skill 只回答「**怎么审**」。门禁在哪个阶段、谁有权确认、不通过怎么打回，归 `eng-workflow` 的 `WORKFLOW.md`。

## 什么时候用

- 「帮我审一下这个 PR / review 这段代码 / 合并前检查」
- 走到 G3 / G7 门禁，需要知道该看哪些点才算审过
- 团队审查标准不一致（有人只看格式、有人只看逻辑）
- 审查意见散在聊天记录里，事后查不到为什么放行

## 给什么

| 内容 | 落点 | 作用 |
|---|---|---|
| A/B/C 分级 | `references/review-levels.md` | 按改动规模配审查深度与时间盒 |
| 四层清单 + 第 5 层 | `references/checklist.md` | 正确性/安全/可维护性/文档同步 + 合并语义，每条写成可执行动作 |
| 语义冲突 | `references/semantic-conflict.md` | 单分支全绿 ≠ 合并后全绿：三类形态与断言补法 |
| 留痕规范 | `references/traceability.md` | 审查记录、门禁联动、追溯要求 |
| 两个模板 | `assets/` | `REVIEW-记录.tpl`、`GATE-意见.tpl` |

## 上手

```bash
/plugin install code-review --marketplace PengCheng-H/yunbian   # Claude Code
npx skills add PengCheng-H/yunbian            # 或
./scripts/install.sh code-review --host workbuddy
```

装上后直接说「审一下这次改动」，或让 agent 按 `references/checklist.md` 逐层过。

## 核心主张

- **分级投入**：不是所有 PR 都逐行看——那只会疲劳，然后放过真正的问题。
- **先机器后人**：lint / 测试 / 类型检查能覆盖的不占用人的注意力。
- **触角而非口号**：写「打开哪个文件、搜什么、跑什么命令」，不写「检查是否有安全问题」。
- **结论必须留痕**：通过 / 打回 / 有条件通过都要写清依据与审查范围。

## 边界

**能做**：改动定级、审查清单与触角、审查留痕、门禁意见模板、问题分流。

**不能做**：定义门禁在哪个阶段 / 谁确认（归 `eng-workflow`）、替人做放行决策、执行部署或合并。

> 与 `eng-workflow` 的 S10-R 区别：本 skill 审「这一个改动对不对」（单版本），S10-R 审「累积下来有没有腐化」（跨版本）。

## 许可

MIT，见仓库根 [LICENSE](../../LICENSE)。