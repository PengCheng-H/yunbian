# Fonts 自托管字体

> 自托管字体文件与**授权说明**。系统字体不用放这里。
> 上级约定见 [`../README.md`](../README.md) §三（什么不该进 git）。

## 一、命名

```
{Family}-{Weight}.{woff2|woff|ttf}
Inter-Regular.woff2
Inter-SemiBold.woff2
MapleMono-Regular.woff2
```

- 拉丁字体用英文 Family 名，中文字体可用中文名但**文件名仍建议 ASCII**（避免跨平台编码问题）。
- 每个 Family 必须同时有 `LICENSE-{Family}.txt`。

## 二、格式优先级

| 格式 | 用途 | 说明 |
|---|---|---|
| `woff2` | 首选 | 压缩率最好，现代浏览器全支持 |
| `woff` | 兜底 | 仅兼容极老浏览器时才保留 |
| `ttf` / `otf` | 软件内嵌 | 小程序、原生 App 的字体资源 |
| `eot` | — | **不再使用**，IE 已淘汰 |

## 三、体积与子集化

- 中文全量字体动辄 5–10MB，**必须子集化**：只保留实际用到的字符集。
- 子集化产物命名加 `-subset`：`NotoSansSC-Regular-subset.woff2`。
- 前端按 `font-display: swap` 加载，并给同度量回退字体，避免布局抖动（FOUT 抖动属于视觉缺陷）。

## 四、授权登记

> **授权不允许自托管的字体不得入库**，只登记外链与购买凭证位置。

| Family | 授权类型 | 允许自托管 | 授权文件 | 备注 |
|---|---|---|---|---|
| <!-- TODO: Inter --> | <!-- TODO: OFL 1.1 --> | <!-- TODO: 是 --> | <!-- TODO: LICENSE-Inter.txt --> | <!-- TODO --> |

## 五、小程序限制

- 小程序对自定义字体支持有限（`wx.loadFontFace` 且有域名限制），优先用系统字体或图片化处理。
- 字体文件计入**主包体积**，务必子集化后再放 [`../export/miniprogram/`](../export/miniprogram/)。