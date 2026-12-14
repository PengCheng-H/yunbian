# Icons 图标集

> 图标 SVG 源 + 导出的 PNG / 雪碧图。装饰性单次用图不放这里。
> 上级约定见 [`../README.md`](../README.md)。

## 一、命名

```
icon-{name}-{size}.{svg|png}
icon-search-24.svg
icon-close-16.svg
```

- `name` 用 kebab-case，语义化（`arrow-left` 而非 `a1`）。
- 尺寸给**目标渲染尺寸**（24 表示 24×24 视口），不是导出倍数。
- 同图标多尺寸各自导出，不改名复用。

## 二、规范

| 项 | 要求 |
|---|---|
| 视口 | 统一 `0 0 24 24`（16 小图标另给 `0 0 16 16`） |
| 线宽 | 统一 1.5 或 2，同一套里不得混用 |
| 颜色 | 源文件用 `currentColor`，便于跟随文字色与暗色模式 |
| 描边端点 | `stroke-linecap="round" stroke-linejoin="round"` |
| 无障碍 | 纯装饰加 `aria-hidden="true"`；有语义则配 `<title>` |

## 三、小程序的特殊限制

> **微信小程序不支持 SVG**。必须二选一：

1. 转 base64 内联进 CSS/模板（适合少量小图标）；
2. 导出 PNG 多倍图放 [`../export/miniprogram/`](../export/miniprogram/)，或用 iconfont 字体。

## 四、清单

| 图标 | 用途 | 尺寸 | 状态 |
|---|---|---|---|
| <!-- TODO: icon-search --> | <!-- TODO: 搜索框 --> | 24 | <!-- TODO: 已用 --> |

## 五、雪碧图

- 图标 > 10 个时生成 `icons-sprite.svg`（前端）或 `icons.png` + `icons.json`（小程序）。
- 坐标表与图必须同时更新，否则视为未完成。