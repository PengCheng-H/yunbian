# env-promotion（部署管理师）

**部署管理师** · 代码从测试到线上，得有一条说得清的线路：往哪条分支合、谁签字、出事了怎么回滚、热修要不要回灌。没有这条线路，每次上线都是一次口头约定。

## 解决什么

多环境团队最常见的混乱不是「不会 Git」，而是**没有一张公认的线路图**：谁往哪条分支合、合之前要满足什么、生产上的热修要不要回灌、发布分支什么时候能删。一旦靠口头约定，并行任务越多，越容易在某次合并里崩掉。

## 什么时候用

- 「我们有 develop / test / release / main，不知道怎么定规矩」
- 要回答「代码从开发到上生产要经过哪些分支、每步谁来批」
- 线上热修后不知道要不要回灌、怎么回灌
- 环境分支越堆越多，说不清哪条能删、哪条是现行发布线
- 团队从 GitFlow 迁 trunk-based（或反向），需要一份迁移判据

**不适用**：单人单环境的仓库；只管打 tag 不管分支（走 `release-ops`）；只管单任务空间隔离（走 `parallel-work`）。

## 给什么

| 内容 | 落点 | 作用 |
|---|---|---|
| 分支拓扑与提升线路 | `references/topology.md` | GitFlow / trunk-based 两极端与中间形态的取舍 |
| 提升准入与签核 | `references/promotion-gates.md` | 每个环境的准入条件、谁签、签什么 |
| 回灌规则与热修旁路 | `references/backflow.md` | 生产热修怎么回到测试线、什么时候可以不回 |

## 上手

```bash
/plugin install env-promotion --marketplace PengCheng-H/yunbian   # Claude Code
npx skills add PengCheng-H/yunbian
./scripts/install.sh env-promotion --host workbuddy
```

## 核心主张

- **单向提升**：代码只朝一个方向流（任务 → 集成 → 预发 → 生产），反向流动必须是**显式回灌**，不能靠合并顺序碰巧实现。
- **环境即准入约束**：代码能进某个环境，必须是它先满足该环境的门禁——而不是「先进去再补」。
- **拓扑由承载力决定**：没有测试/预发环境的仓库不该建 `develop`/`release/*`，因为没有东西消费它们，只会变成没人删的僵尸分支。

## 边界

**能做**：分支拓扑设计、提升准入、回灌规则、GitFlow ↔ trunk-based 迁移判据。

**不能做**：任务空间怎么隔（归 `parallel-work`）、版本号怎么抢 / tag 怎么打 / 回滚怎么做（归 `release-ops`）、工序门禁与确认话术（归 `eng-workflow`）。

> 一句话分工：本 skill 只回答**分支与环境之间怎么走、走之前要什么、走完要不要回灌**。

## 许可

MIT，见仓库根 [LICENSE](../../LICENSE)。