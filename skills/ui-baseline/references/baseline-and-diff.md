# 基线清单、多档合并与 dif

> 为什么需要：截图散在目录里就是一堆图片文件。**manifest 让基线成为"可被程序消费的事实"**——某页非预期缺失能被检出、某档没采到能被发现、某次 dif 的差异能被定位到具体页面与视口。没有 manifest，"基线"只是相册。

---

## 一、manifest 结构

```json
{
  "tool": "<采集工具与版本，如 playwright@1.65 / miniprogram-automator@0.13>",
  "commit": "<采集时的提交 sha，用于反查当时代码状态>",
  "updatedAt": "2026-12-11T12:00:00Z",
  "limitation": {
    "deviceSwitch": "如实写清工具做不到什么",
    "authState": "基线锁住的是哪种登录态"
  },
  "captures": {
    "<视口档>": {
      "viewport": { "width": 390, "height": 844, "dpr": 3 },
      "capturedAt": "2026-12-11T11:58:00Z",
      "pages": [
        {
          "route": "pages/home/index",
          "url": "http://localhost:5173/#/pages/home/index",
          "file": "baseline/c/390/home.png",
          "fileBottom": "baseline/c/390/home.bottom.png",
          "redirected": false,
          "innerWidth": 390,
          "docOverflow": 0,
          "overflowEls": []
        }
      ]
    }
  }
}
```

**四个关键字段**，缺任何一个都会让后面某个判断失效：

| 字段 | 缺了会怎样 |
|------|-----------|
| `commit` | 三个月后不知道这批图对应哪版代码，diff 无从对照 |
| `limitation` | 没人知道工具的限制，下一任维护者会重新踩一遍 |
| `innerWidth`（逐页） | 无法事后判断"这张图是不是在正确视口下拍的" |
| `docOverflow` / `overflowEls` | 只剩图，判溢出要重新跑一遍 |

---

## 二、多档合并：覆盖与追加的边界

**一次运行 = 一档**，脚本必须**合并**写 manifest：

```js
function mergeManifest(tag, capture, manifestPath) {
  let m = { tool: '...', captures: {} };
  if (existsSync(manifestPath)) {
    try {
      const prev = JSON.parse(readFileSync(manifestPath, 'utf8'));
      if (prev && typeof prev === 'object') {
        m = { ...prev, captures: prev.captures || {} };
      }
    } catch { /* 坏文件读不动就用新的，但要报出来，不能静默 */ }
  }
  m.captures[tag] = capture;      // 同档重跑 = 更新这一档，不动其他档
  m.updatedAt = new Date().toISOString();
  writeFileSync(manifestPath, JSON.stringify(m, null, 2));
}
```

**三条纪律**：

1. **同档重跑是"更新"，不是"追加"**：`captures[tag] = capture` 而非 `push`。否则重跑一次就有两份重复记录，读者不知道哪份有效。
2. **其他档不受影响**：只覆盖当前 tag 的键，其他档原样保留。这才能"每次跑一档、多次累积"。
3. **JSON 解析失败必须报出来**：静默用新的 manifest 覆盖，会**无声丢掉之前所有档的记录**。这是最贵的一种数据丢失——图还在盘上，但 manifest 里没有，落盘自检会把它报成 orphan，人容易"顺手删掉"。

---

## 三、落盘自检：防"日志说成功、盘上没文件"

manifest 与磁盘是两份真源，**必须双向核对**：

```js
const onDisk = new Set(readdirSync(dir).filter(f => f.endsWith('.png')));
const inManifest = new Set(
  capture.pages.flatMap(p => [p.file, p.fileBottom].filter(Boolean).map(f => basename(f)))
);
const missing = [...inManifest].filter(f => !onDisk.has(f));   // 登记了但没写盘
const orphan  = [...onDisk].filter(f => !inManifest.has(f));    // 写了盘但没登记
```

| 结果 | 含义 | 处置 |
|------|------|------|
| `missing > 0` | 登记了但盘上没有 | 读者会找不到图 → 采集失败或路径写错，**必须查清** |
| `orphan > 0` | 盘上有但没登记 | 无人引用，迟早被当垃圾删 → 补登记或删图 |
| 两者皆 0 | 一致 | 通过 |

**只核一边不够**。只核 `missing` 会漏掉 orphan（图静静躺着，下次清理时被删，而引用它的文档没人改）；只核 `orphan` 会漏掉 missing（文档里链接的图打不开）。

---

## 四、载体选择：能跑真实渲染层就别用 H5

**这是决定基线长期可用性的一步。**

| 载体 | 优点 | 代价 |
|------|------|------|
| 真机 | 最真实 | 无法自动化、无法批量、不可复现 |
| 开发者工具（真实渲染层） | 接近真机、可自动化 | 工具能力受限（见下） |
| H5 模拟 | 最方便 | `rpx` 按 vw 换算、字体渲染、原生组件（video/map/picker）都与真机不同 |

**结论**：小程序优先走**开发者工具的真实渲染层**；H5 模拟只能看图，不适合做基线——**用它做基线，后续 dif 会大量假阳性**（同一份代码在 H5 与真机上渲染结果不同，diff 把渲染差异当成界面变化）。

**但真实渲染层有它做不到的事，必须如实记录**：

| 常见限制 | 表现 | 应对 |
|----------|------|------|
| 无法切换机型 | 工具无 `changeDevice` 等 API | **一次运行只采当前选中机型**，多档手动切换后重跑并合并 |
| 自定义组件内部节点查不到 | 组件节点查询恒 null | 只能靠截图看，无法断言其尺寸 |
| 元素无 `boundingClientRect()` | 只有 `offset()` / `size()` | 边距自己算，写清算法 |
| 登录态无法预置 | 落到未登录态 | 基线锁住的明确是"未登录用户看到什么" |

**限制必须写进 `manifest.limitation`**，而不是在心里记着。下一任维护者看不到你的记忆，只看到 manifest。

---

## 五、基线 dif 的判读

diff 出来的差异**不都是缺陷**，先分类再下结论：

| 差异类型 | 特征 | 判读 |
|----------|------|------|
| 真实界面变化 | 结构/文案/颜色变了 | 对照 CHANGELOG，是预期改动就更新基线 |
| 渲染噪声 | 亚像素位移、字体抗锯齿 | 可忽略；若占比大，说明基线不稳（DPR 或字体未固定） |
| 压缩差异 | 边缘块状、细线断续 | **压缩参数变了**，不是界面变了 |
| 环境差异 | 数据不同（时间、用户名、随机图） | 采集前必须固定数据源，否则每次 diff 都有 |
| 视口差异 | 布局整体位移 | 两批基线不是同一视口（对照 `innerWidth` 一眼可辨） |

**判读顺序**：先看 `innerWidth` 是否一致（排除视口差异）→ 再看是否压缩参数变化（排除压缩）→ 再看数据是否固定（排除环境）→ 剩下的才是真实界面变化。

---

## 六、反模式

| 反模式 | 后果 |
|--------|------|
| 同档重跑用 `push` 追加 | manifest 里出现重复记录，读者不知道哪份有效 |
| JSON 解析失败时不报错、直接覆盖 | 静默丢掉之前所有档的记录（图还在，登记没了） |
| 只核 missing 不核 orphan | 无引用的图被当垃圾删 |
| 不记 `commit` | 无法反查图对应哪版代码 |
| 限制只写在提交说明里 | 下一任维护者重新踩一遍 |
| 用 H5 做小程序基线 | dif 大量假阳性 |
| 采集时数据不固定 | 每次 diff 都因环境差异而"有变化" |

---

## 七、检查清单

- [ ] manifest 含 `tool` / `commit` / `limitation` / 逐页 `innerWidth` 与 `docOverflow`？
- [ ] 同档重跑是更新（覆盖该 tag），不是追加重复记录？
- [ ] 坏 manifest 会报错，不静默覆盖？
- [ ] 落盘自检 **missing 与 orphan 两边都核**，结果均为 0？
- [ ] 载体选择已考虑"H5 与真机渲染差异"，并选了真实渲染层？
- [ ] 工具做不到的事已写进 `limitation`（不是只写在提交说明）？
- [ ] dif 判读按"视口→压缩→数据→真实变化"顺序排除？
- [ ] 采集前数据源已固定（时间/用户名/随机图）？