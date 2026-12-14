---
name: ui-baseline
description: 界面基线截图与量测工序：多端启动、强制视口、截图与数值同源、命名归档、基线 dif。触发：界面基线、界面截图、截图存档、多视口截图、视口宽度、横向溢出判定、响应式检查、UI 回归、视觉回归、界面审查证据。命中上述触发词必须先加载本 skill，不得只凭项目规则摘要或既有经验跳过。
metadata:
  version: 1.0.2
  agent_created: true
  # 展示名真源，见 code-review/SKILL.md 里的长注释（各平台从哪读的不一样）。
  display_name_zh: 界面检查师
  display_name_en: UI Inspector
  tagline_zh: 截的图其实是 500 宽裁成 390 的假图？统一视口截图，图上的数字和实际对得上
  tagline_en: Fixed viewports and honest screenshots for before/after comparison
---

# 界面检查师（UI Inspector）

## Overview

界面问题最难的不是修，而是**证明它存在**。"这个页面在 390 宽下溢出了"——听起来是个事实，实际可能是一次量测事故：你截的其实是 500 宽的页面，然后裁成了 390 的图。一旦基线本身是错的，后面所有修复、验证、回归都建立在假前提上，而它们**看起来全都正常**。

本 skill 把"截一张图当证据"升级为**可复现的量测工序**：视口必须被自动化 API 强制设定并自证、截图必须与数值同源、命名必须能反查、基线必须能 diff。

理论底座：浏览器的视口与窗口是两个概念、设备指标模拟（CDP `Emulation.setDeviceMetricsOverride`）、证据可追溯（每一张图都能回答"它是在什么视口、什么设备、什么提交上拍的"）。

**边界先行**：本 skill 只回答"**怎么拍到一份可信的界面基线，以及怎么用它判缺陷**"。缺陷怎么修、走哪条发版线路——归项目流程与 `release-ops`。审查结论怎么分级留痕——归 `code-review` / 项目的审查台账。

## When to Use

- 用户说"截个图看看 / 界面在手机上什么样 / 帮我看看有没有溢出"。
- 要做**界面基线**（存档当前样子，供以后 diff）。
- 审查界面缺陷，需要**可复现的证据**。
- 断"横向溢出 / 被裁切 / 叠字"这类**必须靠量测**的结论。
- 已有基线，需要比对前后差异（视觉回归）。

不适用：纯设计评审（看审美，不看量测）；单张示意图；不需要量测的宣传图。

## Core Principles

1. **视口必须由自动化 API 强制设定，禁用 `--window-size`。** `--headless --window-size=W,H` 在 macOS 上会被**最小窗口宽 500px 钳制**——这不是偶发，是必然。你以为在 390 里量，实际在 500 里量。
2. **判定前先自证视口。** 脚本第一件事是断言 `window.innerWidth === 期望值`，不通过就**当场作废**，不准往下判。这一条如果一开始就有，绝大多数"溢出"误判不会产生。
3. **截图必须与量测同源。** "截图看着被切"不能单独作为缺陷证据。必须同时给出 `getBoundingClientRect()` 数值；两者冲突时**以数值为准**。只有图、没有数，就是可被裁剪欺骗的证据。
4. **一次运行 = 一档视口，多档合并。** 不要把多档塞进一次运行去猜；每档单独跑、各自自证，再合并进同一份 manifest。
5. **基线要能反查。** 文件名/目录/manifest 至少能回答：什么端、什么视口、什么设备、什么提交、什么时候。
6. **限制如实记录，不伪装。** 工具做不到的事（如无法切换机型）写进 manifest 的限制字段，不要用"大概是这样"糊过去。

## 产物总览

| 产物 | 落点 | 作用 |
|------|------|------|
| 视口与量测规范 | `references/viewport-measurement.md` | 三条硬规矩、自证断言、`--window-size` 为何必然失真 |
| 截图与命名规范 | `references/capture-and-naming.md` | 目录结构、命名规则、同源要求、压缩与归档 |
| 基线 dif 与限制 | `references/baseline-and-diff.md` | manifest 结构、多档合并、限制字段、差量判读 |
| 采集脚本 | `scripts/capture.sh` | 单档采集骨架：起浏览器 → 自证视口 → 截图 + 量测 → 写 manifest |
| manifest 模板 | `assets/baseline-manifest.json.tpl` | 基线清单结构（含 limitation 字段） |

## Workflow

> **先加载再动手**：命中「When to Use」的场景时必须先把本 skill 加载进会话，不得只凭项目规则摘要或既有经验跳过。

### Step 1 — 定基线维度

先写清三件事：**测哪些页面**（从路由/页面清单动态取，不手写死列表）、**哪几档视口**（至少一档窄屏 + 一档桌面）、**基线名称与提交**。

- 产物：页面清单来源 + 视口档位 + 基线标识（`v<版本>/<端>/<视口>`）。
- 验收：页面清单是**从源码动态读出来的**（`pages.json` / 路由表），不是手抄——手抄必漏。

### Step 2 — 起服务并确认可访问

```bash
# 起前先自检端口（并行开发时尤其重要，见 parallel-work 的 resource-isolation）
lsof -nP -iTCP:"${PORT:-5173}" -sTCP:LISTEN || echo "端口空闲"
```

- 产物：可访问的本地地址。
- 验收：`curl -sI` 返回 200。**服务没起来就截图，截到的是错误页**，而它会被当成"页面长这样"存进基线。

### Step 3 — 采集：强制视口 + 自证 + 截图与量测同源

```bash
./scripts/capture.sh --url "http://localhost:${PORT}/#/pages/home/index" \
  --viewport 390x844 --tag "home-390" --out docs/assets/baseline
```

脚本内部必须做三件事，缺一不可：

1. **强制视口**：Playwright `newContext({ viewport: {width, height} })` 或 CDP `Emulation.setDeviceMetricsOverride`。
2. **自证**：`if (innerWidth !== EXPECTED_W) throw` —— 视口没生效就作废，不产出图。
3. **同源**：同一页面上下文里取截图 + `getBoundingClientRect()` + `scrollWidth/clientWidth`（判溢出），一起写进 manifest。

- 产物：截图 + 同页数值 + manifest 条目。
- 验收：manifest 里每张图都有对应数值；`innerWidth` 与期望值一致。详见 `references/viewport-measurement.md`。

### Step 4 — 换档重跑并合并

**一次运行只采一档。** 换视口重新跑，脚本把结果**合并**进同一份 manifest 的 `captures` 下，不互相覆盖。

- 产物：多档合一的 manifest。
- 验收：manifest 里各档并存；重跑同一档是**更新**而不是追加重复条目。

### Step 5 — 落盘自检（防"日志说成功、盘上没文件"）

```bash
# manifest 里登记的文件 vs 磁盘实际，两边都要核
missing=$(...在 manifest 但不在磁盘...)
orphan=$(...在磁盘但不在 manifest...)
```

- 产物：`missing=0 / orphan=0` 的结论。
- 验收：**两边都核**。只核一边会漏掉两类事故：登记了但没写盘（读者找不到图）、写了盘但没登记（图无人引用，迟早被当垃圾删）。

### Step 6 — 判缺陷（用数值，不用图感）

判定"溢出/被裁切/叠字"的判据必须是数值：

```js
// 横向溢出：文档宽度超过视口
document.documentElement.scrollWidth > window.innerWidth
// 元素越界：右缘超过视口宽
el.getBoundingClientRect().right > window.innerWidth + 0.5
```

- 产物：越界元素清单（选择器 + rect 数值）。
- 验收：每条缺陷结论都附数值。**"截图看着被切"单独不成立**——见 `references/viewport-measurement.md` 的三组反证法。

## Bundled Resources

- `references/viewport-measurement.md` — 三条硬规矩、为什么 `--window-size` 必然失真（含 500px 钳制与 `(500−400)/2=50` 的指纹）、自证断言、缺省 vs 真实视口的反证法。
- `references/capture-and-naming.md` — 目录结构、命名规则（端/页面/视口/状态）、状态快照的取舍、压缩策略与画质下限。
- `references/baseline-and-diff.md` — manifest 结构与多档合并、限制字段、基线 dif 的判读方法（哪些差异是噪声）。
- `scripts/capture.sh` — 单档采集骨架（需按项目替换浏览器驱动与选择器），含视口自证与落盘自检。
- `assets/baseline-manifest.json.tpl` — 基线清单结构模板，含 `limitation` 字段。

## 边界

**能做**：界面基线采集与归档、可复现的视口量测、溢出类缺陷的数值判定、多档基线合并、视觉回归 dif。

**不能做**：修界面缺陷、断言"设计是否好看"、替代真机测试（模拟器与真机在字体渲染、原生组件上仍有差异）、自动判定"这是不是 bug"（数值只给事实，判定要有业务判断）。

> 真机与小程序的渲染差异见 `references/baseline-and-diff.md` 的载体选择一节：**能跑真实渲染层就跑真实渲染层**，H5 模拟的 `rpx` 换算与原生组件差异会让后续 dif 大量假阳性。