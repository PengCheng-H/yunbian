## 改了什么

一句话说明。

## 为什么改

背景与动机；如果修的是 Issue，写 `Fixes #<编号>`。

## 改动类型

- [ ] 修正（fix）：错字、断链、误报、表述
- [ ] 新能力（feat）：新 reference / 模板 / 脚本 / skill
- [ ] 文档（docs）：README / 指南 / 治理文件
- [ ] 工程（chore）：CI / 发版脚本 / 仓库配置

## 本地验收（已执行请打勾）

- [ ] `./scripts/verify.sh` → 0 错误
- [ ] 端到端 init + verify（若动了模板/脚本）：临时目录生成无断链、无孤儿
- [ ] 相关脚本回归（test-release / test-install / test-push-main）
- [ ] 三处版本一致（VERSION / frontmatter / CHANGELOG）
- [ ] `AGENTS.md` / `README.md` 标注版本同步
- [ ] `SKILL.md` ≤ 150 行、description 是一句话 + 触发词

```text
# 贴关键验收输出
```

## 单一真源检查

这次改动是否：

- 在两处写了同一条信息？→ 改为一处真源 + 别处链接
- 把方法论复制进了模板？→ 改为在 `WORKFLOW.md` 引用
- 给版本/ tag 建了新的对照表？→ 先确认 `CHANGELOG.md` 是否已承担

## 需要维护者注意的

例如：是否需要升版本、是否影响存量项目骨架、是否需要发版。
