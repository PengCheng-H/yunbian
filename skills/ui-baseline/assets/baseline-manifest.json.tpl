{
  "_comment": "界面基线清单模板。{{占位符}} 由采集脚本替换；captures 下按视口档分键，多档合并写入。",
  "tool": "{{采集工具与版本，如 playwright@1.65 / miniprogram-automator@0.13}}",
  "commit": "{{采集时的提交 sha，用于反查当时代码状态}}",
  "updatedAt": "{{ISO 时间戳}}",
  "limitation": {
    "deviceSwitch": "{{工具做不到什么——如无法切换机型时，写清『一次运行只采一档，多档手动切换后重跑并合并』}}",
    "customComponent": "{{自定义组件内部节点是否可查询}}",
    "noBoundingRect": "{{元素是否只有 offset/size 而无 boundingClientRect}}",
    "authState": "{{基线锁住的是哪种登录态——如『未登录用户看到什么』}}"
  },
  "captures": {
    "{{视口档，如 390 或 1440}}": {
      "viewport": { "width": 0, "height": 0, "dpr": 0 },
      "capturedAt": "{{ISO 时间戳}}",
      "pages": [
        {
          "spec": "{{清单里的地址（相对路径或完整 URL）}}",
          "url": "{{实际请求的完整地址}}",
          "landedUrl": "{{实际落地地址；与 url 不同 = 被重定向（如未登录跳登录页），这是有效基线不是失败}}",
          "file": "{{相对 baseline 目录的图片路径，如 c/390/home.png}}",
          "fileBottom": "{{滚到底那一截；长页面必须有}}",
          "innerWidth": 0,
          "docScrollWidth": 0,
          "docClientWidth": 0,
          "docOverflow": 0,
          "overflowEls": [
            { "sel": "{{选择器}}", "right": 0 }
          ]
        }
      ]
    }
  }
}