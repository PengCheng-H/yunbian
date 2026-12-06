# 贡献指南

感谢你愿意让芸编更好。这个仓库的每一条规则都来自"踩过坑之后不想再踩第二次"，所以贡献时**规则本身也是产物的一部分**——请按下面的路径走，它同时也是你自己改动会被验收的清单。

---

## 一、先分清你要改什么

| 改动类型 | 例子 | 走哪条路径 |
|----------|------|-----------|
| 用 skill 时发现问题 | 模板断链、脚本报错、方法论说不清 | 提 Issue（用对应模板），或直接修后提 PR |
| 改现有 skill 内容 | 改 references、模板、脚本、description | 本文 §二 → §三 → §四 |
| 新增 skill | 一个新能力包 | 先读 `docs/新增-skill-规范.md`，再按 §二 → §三 → §四 |
| 改仓库治理文件 | AGENTS.md、README、CI、发版脚本 | 本文 §二 → §三（发版前人工确认） |

**不确定属于哪类？** 先开一个 Issue 描述背景，维护者会帮你定位——比直接改错地方再返工省事。

---

## 二、动手前必读

1. [`AGENTS.md`](./AGENTS.md) — 本仓库的工作边界、改动分级（A/B/C）、DoD 同步清单、发版判断决策树。**这是强制的**，它定义了什么能改、改完必须同步什么。
2. [`docs/新增-skill-规范.md`](./docs/新增-skill-规范.md) — 若新增 skill，目录结构、SKILL.md 硬要求、模板与脚本规范、验收标准都在这里。
3. 对应 skill 的 `CHANGELOG.md` — 看清历史演进，避免重复已废弃的做法。

两条硬规则（违反会直接打回）：

- **单一真源**：同一条信息只写一处，别处只放链接。想加"版本对照表"前先看 `CHANGELOG.md` 是不是已经承担了这个职责。
- **模板不写具体项目名 / 路径 / 凭证**：用 `{{PROJECT_NAME}}` 占位符和 `<!-- TODO -->` 提示。

---

## 三、本地验收（提交前逐条过）

```bash
# 1. 仓库自检：结构、frontmatter、模板内部链接、导航版本一致性
./scripts/verify.sh

# 2. 若动了 eng-doc-system 的脚本/模板：跑端到端（临时目录，不碰你的项目）
TMP=$(mktemp -d)
python3 skills/eng-doc-system/scripts/init_doc_system.py "$TMP" --name 演示
python3 skills/eng-doc-system/scripts/verify_doc_system.py "$TMP"

# 3. 脚本回归（若动了对应脚本）
./scripts/test-release.sh
./scripts/test-install.sh
./scripts/test-push-main.sh
```

还有几条人工检查脚本查不出来，请自己确认：

- [ ] `SKILL.md` 的 `description` 是否仍是一句话 + 触发词（不是能力罗列）？
- [ ] `SKILL.md` 是否 ≤ 150 行？细节下沉到 `references/` 了吗？
- [ ] 新增的 `.tpl` 相对链接目标都存在吗？（`verify.sh` 会查，但只在 `doc-kit/` 下）
- [ ] `VERSION` / `SKILL.md` frontmatter / `CHANGELOG.md` 三处版本一致吗？
- [ ] `AGENTS.md` / `README.md` 里标注的 skill 版本同步了吗？

---

## 四、提交与发版

- **提交信息**：用 `feat:` / `fix:` / `docs:` / `chore:` 前缀，一句话说清改了什么。例：`docs: 补 docsite 站点骨架与故障排查手册`。
- **不要自己打 tag / 发版**：tag 号是全局唯一资源，多会话并行时会抢号。发版由维护者用 `./scripts/release.sh repo-vX.Y.Z` + `./scripts/push-main.sh` 执行（详见 `AGENTS.md` §5）。
- **PR 描述**：说明"为什么改"而不只是"改了什么"；若修的是某个 Issue，写 `Fixes #<编号>`；附上面验收命令的输出结论。

---

## 五、行为准则

参与即表示你同意遵守 [`CODE_OF_CONDUCT.md`](./CODE_OF_CONDUCT.md)。安全漏洞不要公开提 Issue，按 [`SECURITY.md`](./SECURITY.md) 的渠道私下报告。

---

## 六、新 skill 的特别说明

新 skill 与 `eng-doc-system` 必须**职责分离**：前者管"某类活动怎么做"，后者管"信息放哪 + 工序 + 门禁"。连接方式是在 `docs/WORKFLOW.md` 对应阶段**引用**新 skill，而不是把方法论复制进模板——复制即双真源，会破坏这套体系的立身之本。

候选 skill 与优先级见 [`ROADMAP.md`](./ROADMAP.md)。P3 及以下的候选在需求不明确时先停在 roadmap，不急着建目录。
