# Export / Android 切图与图标

> Android 资源按密度分桶。载体约束见 [`../../README.md`](../../README.md) §一。

## 一、密度桶与倍率

| 桶 | 倍率 | 基准密度 |
|---|---|---|
| `mdpi` | 1x | 160dpi |
| `hdpi` | 1.5x | 240dpi |
| `xhdpi` | 2x | 320dpi |
| `xxhdpi` | 3x | 480dpi |
| `xxxhdpi` | 4x | 640dpi |

- 至少提供 `xhdpi` 以上；`mdpi` 在新机上已很少用到，但低端机仍可能需要。
- **应用图标与启动图单独放**，不要混在页面切图里。

## 二、推荐目录映射

```
res/
├── mipmap-mdpi/     ic_launcher.png
├── mipmap-hdpi/
├── mipmap-xhdpi/
├── mipmap-xxhdpi/
├── mipmap-xxxhdpi/
└── drawable-xxhdpi/ 页面切图
```

## 三、命名

```
{用途}_{模块}_{状态}.png
ic_launcher.png
btn_submit_disabled.png
```

- 小写下划线（Android 惯例），与 Web 的连字符区分开。
- 图标用 `ic_` 前缀，便于与页面切图区分。

## 四、登记

| 资源 | 密度桶 | 用途 | 结论 |
|---|---|---|---|
| <!-- TODO: ic_launcher --> | <!-- TODO: mdpi~xxxhdpi --> | <!-- TODO: 应用图标 --> | <!-- TODO --> |

## 五、注意

- 9-patch（`.9.png`）用于可拉伸背景，能显著省体积；改时别丢黑边标记。
- Vector Drawable（`<vector>`）优先于位图，一处定义多密度适配。
- 启动图（Splash）在各版本 Android 上机制不同，出图前查当期官方规范。