#!/usr/bin/env python3
"""
验收检查：确认目标项目的文档体系骨架完整、运行期工序完整、索引链接有效、无占位符残留。

用法：python3 verify_doc_system.py <目标项目根目录> [--mode full|lite]

检查项：
  1. 必备文件（含 docs/WORKFLOW.md）；--mode lite 时不含 lite 主动跳过的目录
  2. 运行期工序结构（S0–S10、S6.5、四道人门禁 + CI、留痕、热修、DoD、Mermaid）
  3. docs/README.md 的"目录 ↔ 工序"映射表
  4. 相对链接有效性（跳过 versions/archive 历史快照）
  5. 未替换的 {{占位符}} 与 <!-- TODO -->
  6. AGENTS.md 行数、token 体量与推荐章节
  7. 视觉方案（design/05-视觉方案.md）八节结构（缺失只报警告，兼容旧文档树）
  8. 常驻上下文体量：AGENTS.md / context.md / 开工必读合计的 token 上限
  9. 审查台账（audit/01）与审查基线（audit/00）的结构：触发判据表、锚点表、
     触角、不合格信号、变异抽验（缺失只报警告，lite 模式不生成 audit/）

退出码：0 = 无错误（可能有警告），1 = 有错误，2 = 参数/路径错误。
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

SKILL_ROOT = Path(__file__).resolve().parent.parent
MANIFEST_REL = "docs/.doc-system.json"


def skill_version() -> str:
    try:
        return (SKILL_ROOT / "VERSION").read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def vtuple(v: str) -> tuple[int, ...]:
    parts = re.findall(r"\d+", v or "")
    return tuple(int(p) for p in parts[:3]) if parts else (0, 0, 0)


def version_kind(old: str, new: str) -> str:
    o, n = vtuple(old), vtuple(new)
    if n[0] != o[0]:
        return "MAJOR"
    if n[1] != o[1]:
        return "MINOR"
    return "PATCH"


# ─── 常驻上下文体量上限 ────────────────────────────────────────────
# 这两个文件是 agent 每次请求都会带着的常驻上下文（AGENTS.md 由工具自动注入，
# context.md 被 AGENTS.md 要求开工必读）。它们超标的代价不是"读慢一点"，而是
# 挤掉任务本身的上下文、以及每条指令被稀释。所以钉成可验收的阈值。
#
# 阈值取值依据：业内共识是根指令文件 150–200 行 / 约 3k token 量级；
# context.md 只写"现在是什么样"，应当显著更小。
AGENTS_MAX_LINES = 200      # 与 SKILL.md「100–200 行」一致（原实现是 220，文档代码不一致）
AGENTS_MAX_TOKENS = 4000    # 约 200 行中文表格的实测上限，再高就该做渐进式披露
CONTEXT_MAX_TOKENS = 1500   # 状态快照，超过说明在写流水账
BOOTSTRAP_MAX_TOKENS = 6000  # 开工必读合计（AGENTS.md + context.md）


def estimate_tokens(text: str) -> int:
    """粗估 token 数（不联网、不依赖 tokenizer）。

    中文约 0.75 token/字、ASCII 约 0.28 token/字符——对"是否超标"这个判断足够，
    不追求与具体模型分词器逐字一致。宁可略高估，因为超标是警告而非硬阻断。
    """
    cjk = sum(1 for ch in text if "\u4e00" <= ch <= "\u9fff")
    ascii_ = len(text) - cjk
    return int(cjk * 0.75 + ascii_ * 0.28)


def check_context_budget(root: Path, warnings: list[str]) -> None:
    """检查常驻上下文的三档 token 上限，并核对「开工必读」口径是否自洽。

    只用警告不用错误：体量是渐进劣化，不该阻断验收——但必须每次可见，
    否则会像历史上那样"没人察觉副本已经膨胀"。
    """
    agents = root / "AGENTS.md"
    context = root / "docs/context.md"

    a_tok = c_tok = 0
    if agents.is_file():
        a_tok = estimate_tokens(agents.read_text(encoding="utf-8"))
        if a_tok > AGENTS_MAX_TOKENS:
            warnings.append(
                f"AGENTS.md 约 {a_tok} token，超过 {AGENTS_MAX_TOKENS} 的建议上限"
                f"（每次请求都会加载；把只在特定阶段用得上的细节移到 docs/ 并在 §6 指路）"
            )
    if context.is_file():
        c_tok = estimate_tokens(context.read_text(encoding="utf-8"))
        if c_tok > CONTEXT_MAX_TOKENS:
            warnings.append(
                f"docs/context.md 约 {c_tok} token，超过 {CONTEXT_MAX_TOKENS} 的建议上限"
                "（只写「现在是什么样」；流水账应由 changelog.md 承载）"
            )
    if a_tok and c_tok:
        total = a_tok + c_tok
        if total > BOOTSTRAP_MAX_TOKENS:
            warnings.append(
                f"开工必读两份合计约 {total} token，超过 {BOOTSTRAP_MAX_TOKENS} 的建议上限"
            )

    # 「开工必读」口径必须只有两份。四处各说各的（曾出现两件/三件/四件/五件四种说法，
    # 最大差 8716 token）比单纯超标更糟：agent 不知道听谁的。
    readme = root / "docs/README.md"
    if readme.is_file():
        text = readme.read_text(encoding="utf-8")
        for stale in ("必读三件套", "必读四件", "必读五件"):
            if stale in text:
                warnings.append(
                    f"docs/README.md 仍写着「{stale}」——开工必读只有 AGENTS.md + context.md 两份"
                )
                break


REQUIRED = [
    "AGENTS.md",
    "DEPLOYMENT.md",
    "docs/README.md",
    "docs/WORKFLOW.md",
    "docs/context.md",
    "docs/note.md",
    "docs/blockers.md",
    "docs/changelog.md",
    "docs/versions/README.md",
    "docs/prd/README.md",
    "docs/design/README.md",
    "docs/architecture/README.md",
    "docs/testing/README.md",
    "docs/config/README.md",
    "docs/cicd/README.md",
    "docs/help/README.md",
]

# --mode lite 时 init_doc_system.py 主动跳过、因而不作为必备的产物。
# 必须与 init_doc_system.py 的 LITE_SKIP 语义保持一致。
LITE_OPTIONAL = {"docs/config/README.md", "docs/help/README.md"}

# lite 模式下根本不存在的路径（目录或文件）。指向它们的链接不算断链。
# 必须与 init_doc_system.py 的 LITE_SKIP / LITE_SKIP_OUTPUTS 保持一致。
LITE_ABSENT = (
    "docs/config/",
    "docs/help/",
    "docs/audit/",
    "docs/architecture/adr/",
    "docs/cicd/04-发布记录.md",
    "docs/design/05-视觉方案.md",
    "docs/assets/design-src/",
    "docs/assets/mockups/",
    "docs/versions/assets/",
)

# 非界面项目（台账 ui=false）根本不存在的路径。
# 必须与 init_doc_system.py 的 UI_SKIP / UI_SKIP_OUTPUTS 保持一致。
UI_ABSENT = (
    "docs/assets/",
    "docs/versions/assets/",
    "docs/design/05-视觉方案.md",
)

# 当前校验上下文下的「不会生成」路径集，由 main() 按 mode 与台账 ui 装配后使用。
_ABSENT_PATHS: tuple[str, ...] = LITE_ABSENT

# 视觉与设计资源目录：图形化项目必备。
# 每个子目录都必须有 README.md 占位——空目录 git 不跟踪，靠占位文件才真正落地。
ASSET_DIRS = (
    "docs/assets/README.md",
    "docs/assets/design-src/README.md",
    "docs/assets/reference/README.md",
    "docs/assets/ui-demo/README.md",
    "docs/assets/export/README.md",
    "docs/assets/icons/README.md",
    "docs/assets/fonts/README.md",
    "docs/assets/mockups/README.md",
    "docs/versions/assets/README.md",
)

# lite 模式下不生成的资源子目录（README 本身也不查）
ASSET_DIRS_LITE_SKIP = {
    "docs/assets/design-src/README.md",
    "docs/assets/mockups/README.md",
    "docs/versions/assets/README.md",
}

# 运行期工序的最低结构要求：键=检查项，值=判定函数
WORKFLOW_CHECKS = {
    "S0–S10 全阶段": lambda t: all(f"S{i}" in t for i in range(11)),
    "S6.5 提交·打tag·推送": lambda t: "S6.5" in t and "tag" in t and ("push" in t or "推送" in t),
    "四道人门禁 G1/G3/G5/G7": lambda t: all(g in t for g in ("G1", "G3", "G5", "G7")),
    "CI 机器门禁": lambda t: "CI" in t,
    "门禁留痕": lambda t: "留痕" in t,
    "热修旁路": lambda t: "热修" in t,
    "DoD 分级": lambda t: "DoD" in t,
    "Mermaid 总览图": lambda t: "```mermaid" in t,
}

SKIP_DIRS = {".git", ".workbuddy", "node_modules", "dist", "build"}
SOURCE_SUFFIXES = {".md", ".mdx"}

# 视觉方案：涉界面项目的视觉契约。lite 模式不生成，故只做「存在则校验、缺失则提醒」。
# 只认小节标题，避免正文顺带提到关键词就算通过。
VISUAL_SPEC = "docs/design/05-视觉方案.md"
VISUAL_SECTIONS = {
    "设计令牌": ("设计令牌", "令牌"),
    "组件状态矩阵": ("组件状态", "状态矩阵"),
    "数据可视化": ("可视化", "图表"),
    "无障碍": ("无障碍",),
    "视觉验收": ("验收",),
}


def manifest_ui(root: Path) -> bool | None:
    """读台账里的 ui 标记：True=涉界面，False=明确非界面，None=未知（老骨架没这字段）。"""
    path = root / MANIFEST_REL
    try:
        m = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if isinstance(m, dict) and "ui" in m:
        return bool(m["ui"])
    return None


def check_visual_spec(root: Path, warnings: list[str], mode: str = "full",
                      ui: bool | None = None) -> None:
    spec = root / VISUAL_SPEC
    if not spec.is_file():
        # lite 有意不生成；台账里明确标了「非界面」的也不生成。
        # 两种情况都不是缺陷，只有"涉界面却没生成"才值得提醒。
        if mode == "full" and ui is not False:
            warnings.append(f"未生成 {VISUAL_SPEC}（涉界面项目建议补齐：令牌/组件九态/图表/无障碍）")
        return
    text = spec.read_text(encoding="utf-8")
    headings = [ln for ln in text.splitlines() if ln.startswith("#")]
    for name, keys in VISUAL_SECTIONS.items():
        if not any(any(k in h for k in keys) for h in headings):
            warnings.append(f"{VISUAL_SPEC} 缺少必需小节: {name}")


def check_manifest(root: Path, problems: list[str], warnings: list[str]) -> None:
    """读 docs/.doc-system.json，判断这套骨架是不是旧版 skill 生成的。

    没有台账只提醒不报错：老项目（本机制之前生成的）本来就没有，
    但这正是"看不出项目该不该迁移"的根因，所以值得提醒一次。
    """
    path = root / MANIFEST_REL
    if not path.is_file():
        warnings.append(
            f"缺 {MANIFEST_REL}：无法判断骨架由哪一版 skill 生成。"
            "重跑 init（加 --force 会覆盖已有内容，先备份）即可补上台账"
        )
        return
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        problems.append(f"{MANIFEST_REL} 解析失败: {exc}")
        return

    made = str(manifest.get("version") or "")
    cur = skill_version()
    if not made:
        warnings.append(f"{MANIFEST_REL} 未记录 version 字段")
    elif cur and vtuple(made) < vtuple(cur):
        kind = version_kind(made, cur)
        warnings.append(
            f"骨架由 skill {made} 生成，当前 skill 为 {cur}（{kind}）——"
            "对照 skill 的 CHANGELOG 判断是否需补齐新增模板；迁移由人决定，脚本不改内容"
        )
    elif cur and vtuple(made) > vtuple(cur):
        warnings.append(f"骨架版本 {made} 高于当前 skill {cur}，可能用了更新版本的模板")


def is_skipped(path: Path) -> bool:
    return any(part in SKIP_DIRS for part in path.parts)


def check_workflow(root: Path, problems: list[str], warnings: list[str]) -> None:
    wf = root / "docs/WORKFLOW.md"
    if not wf.is_file():
        return
    text = wf.read_text(encoding="utf-8")
    failed = [name for name, fn in WORKFLOW_CHECKS.items() if not fn(text)]
    for name in failed:
        warnings.append(f"WORKFLOW.md 缺少工序要素: {name}")

    # 未定制的 TODO 提示
    todo = text.count("<!-- TODO")
    if todo:
        warnings.append(f"WORKFLOW.md 还有 {todo} 处 TODO 未按项目定制（分支/tag/远端/话术）")


def check_readme_map(root: Path, warnings: list[str]) -> None:
    readme = root / "docs/README.md"
    if not readme.is_file():
        return
    text = readme.read_text(encoding="utf-8")
    if "工序" not in text or "S0" not in text:
        warnings.append("docs/README.md 缺少「目录 ↔ 工序」映射表（建议按 S 阶段列出产物落点）")
    if "WORKFLOW.md" not in text:
        warnings.append("docs/README.md 未索引 WORKFLOW.md（AI 必读应包含工序地图）")


def check_links(root: Path, warnings: list[str]) -> None:
    """相对链接有效性。

    本模式/项目形态下不会生成的产物（lite 跳过的目录、非界面项目的 assets 等），
    init 已把指向它们的链接降级为纯文本；这里再兜一层——
    指向 _ABSENT_PATHS 的链接不算断链，否则用户会看到一堆本不该存在的红。
    """
    link_re = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
    for md in root.rglob("*.md"):
        if is_skipped(md) or "archive" in md.parts:
            continue
        try:
            text = md.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        for m in link_re.finditer(text):
            raw = m.group(1).strip()
            if not raw or raw.startswith(("http://", "https://", "#", "mailto:", "/", "file:")):
                continue
            if " " in raw:  # 带标题的链接，跳过
                continue
            target_rel = raw.split("#")[0]
            if not target_rel:
                continue
            target = (md.parent / target_rel)
            if not target.exists():
                if _lite_absent(root, target):
                    continue
                warnings.append(f"断链: {md.relative_to(root)} -> {raw}")


def _lite_absent(root: Path, target: Path) -> bool:
    """本模式/项目形态下本就不生成的路径，用于豁免断链判定。"""
    try:
        rel = target.resolve().relative_to(root.resolve()).as_posix()
    except (ValueError, OSError):
        return False
    return any(rel == p.rstrip("/") or rel.startswith(p.rstrip("/") + "/") for p in _ABSENT_PATHS)


def check_assets(root: Path, problems: list[str], warnings: list[str], mode: str = "full",
                 ui: bool | None = None) -> None:
    """视觉与设计资源目录：图形化项目的图片/切图/图标/字体落点。

    缺失只警告不报错，且台账里明确标了「非界面」（ui=false）的项目完全不提醒——
    纯后端 / CLI 项目要视觉规范是噪音，提醒一百次也不会去建。
    但只要 assets/ 存在，就要求各子目录有 README 占位
    （空目录 git 不跟踪，没有 README 等于目录不存在）。
    """
    top = root / "docs/assets/README.md"
    expected = [p for p in ASSET_DIRS if mode == "full" or p not in ASSET_DIRS_LITE_SKIP]

    if not top.is_file():
        if mode == "full" and ui is not False:
            warnings.append(
                "未生成 docs/assets/：图形化项目（前端/小程序/原生 App）会缺图片、切图、图标、字体的落点。"
                "涉界面项目建议补齐（跑 init --ui yes 会带出全套，或手工建并写 README）；"
                "纯后端/CLI 项目可用 --ui no 重跑或手工建台账标 ui=false 以消除此提醒"
            )
        return

    for rel in expected:
        if not (root / rel).is_file():
            warnings.append(f"资源目录缺少占位 README（空目录 git 不跟踪，等于目录不存在）: {rel}")

    # 索引覆盖：assets/README.md 必须链到各子目录，否则子目录的 README 会被判孤儿
    # （lite 模式检查的范围已由 expected 收窄，被跳过的子目录不参与校验）
    try:
        text = top.read_text(encoding="utf-8")
    except OSError:
        return
    for rel in expected:
        # docs/assets/export/README.md -> "export"；docs/assets/README.md 只有 3 段，跳过
        parts = rel.split("/")
        if len(parts) != 4 or parts[0] != "docs" or parts[1] != "assets":
            continue
        sub = parts[2]
        if f"./{sub}/)" not in text and f"`{sub}/`" not in text:
            warnings.append(f"docs/assets/README.md 未索引子目录: {sub}/")


def check_orphans(root: Path, warnings: list[str]) -> None:
    """docs/ 下没有任何索引指向的 .md —— 存量接入后最常见的残留。

    链接指向目录时（`./prd/`）视为引用了该目录的 README.md，与体系索引惯例一致。
    """
    docs = root / "docs"
    if not docs.is_dir():
        return
    md_files = [p for p in docs.rglob("*.md") if not is_skipped(p) and "archive" not in p.relative_to(docs).parts]
    link_re = re.compile(r"\[[^\]]*\]\(([^)#\s]+)\)")
    refs: set[Path] = set()
    for md in md_files:
        try:
            text = md.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for raw in link_re.findall(text):
            if raw.startswith(("http://", "https://", "mailto:", "file:", "/")):
                continue
            try:
                resolved = (md.parent / raw).resolve()
            except OSError:
                continue
            refs.add(resolved)
            if resolved.is_dir():
                refs.add(resolved / "README.md")

    entry = (docs / "README.md").resolve()
    orphans = [p.relative_to(root).as_posix() for p in md_files if p.resolve() not in refs and p.resolve() != entry]
    for rel in orphans[:10]:
        warnings.append(f"孤儿文档（无任何索引指向，接入时须判废并挂进索引或合并）: {rel}")
    if len(orphans) > 10:
        warnings.append(f"...另有 {len(orphans) - 10} 个孤儿文档未列出")


ADOPTION = "docs/adoption/00-接入盘点.md"
REGISTRY = "docs/versions/registry.md"
AUDIT_LEDGER = "docs/audit/01-审查台账.md"
AUDIT_BASELINE = "docs/audit/00-审查基线.md"

# 台账必须有的两张表。按表头关键词识别——列顺序可能按项目调整，但列名不能没有。
LEDGER_TABLES = {
    "触发判据": ("信号", "阈值"),           # §一 触发判据与阈值
    "审查历史": ("审查日期", "提交范围"),    # §三 锚点表（判据算不出来的根源）
}


def _is_sep_row(cells: list[str]) -> bool:
    """判断一行（已切成单元格）是不是 Markdown 表格的分隔行 `|---|---|`。"""
    sep = re.compile(r":?-{2,}:?")
    return bool(cells) and all(sep.fullmatch(c) for c in cells if c)


def _table_headers(lines: list[str]) -> list[list[str]]:
    """提取 Markdown 表格的**表头行**单元格。

    必须靠「下一行是分隔行（|---|）」来认表头——只按"这一行含某关键词"判会误判：
    数据行 `| 强制信号 | … 不等阈值，命中即触发 |` 同时含「信号」和「阈值」，
    会被当成表头，于是真正表头被改坏时检查照样通过（假阴性）。
    """
    heads: list[list[str]] = []
    for i in range(len(lines) - 1):
        if not lines[i].lstrip().startswith("|"):
            continue
        if not lines[i + 1].strip().startswith("|"):
            continue
        nxt = [c.strip() for c in lines[i + 1].strip().strip("|").split("|")]
        if _is_sep_row(nxt):
            heads.append([c.strip() for c in lines[i].strip().strip("|").split("|")])
    return heads


def check_audit_ledger(root: Path, warnings: list[str]) -> None:
    """审查台账与基线：周期审查机制能否真的被触发，全靠这两份文件的结构。

    这里只校验"结构在不在"，不校验"填得对不对"——填得对不对是人审的事。
    但结构缺了会静默失效：台账没有锚点表 → 「自上次审查起」无法计算 →
    四类数量信号永远算不出 → 周期审查永远不会触发，而**没有任何报错**。

    为什么只报警告不报错：这三份是 1.11.0 才新增的，用旧版 skill 生成的骨架
    天然没有它们。设成硬性必备会让所有存量项目升级后立刻验收失败——而它们
    并没有做错任何事。警告足以让新项目补上，也不会打断存量项目。
    """
    ledger = root / AUDIT_LEDGER
    baseline = root / AUDIT_BASELINE

    # lite 模式不生成 audit/，缺两份文件是正常的（需要时按模板自建）。
    if not ledger.is_file() and not baseline.is_file():
        warnings.append(
            f"未生成 docs/audit/ 审查体系：单版本门禁看不出累积型腐化"
            "（同类 bug 反复、测试全绿但断言不住、依赖老化、性能漂移）。"
            "需要时按 skill 的 assets/doc-kit/audit/ 自建三份并挂进索引"
        )
        return

    if ledger.is_file():
        text = ledger.read_text(encoding="utf-8", errors="replace")
        lines = text.splitlines()
        heads = _table_headers(lines)
        for name, keys in LEDGER_TABLES.items():
            hit = any(all(any(k in c for c in hdr) for k in keys) for hdr in heads)
            if not hit:
                warnings.append(
                    f"{AUDIT_LEDGER} 找不到「{name}」表（表头须同时含 "
                    f"{' / '.join(keys)}）——触发判据将无法计算，周期审查永远不会触发"
                )
        # 锚点表的「提交范围」若仍是占位 sha，下一轮算不出累积量
        anchor_hdr = next((h for h in heads
                           if any("提交范围" in c for c in h)), None)
        if anchor_hdr is not None:
            col = next(i for i, c in enumerate(anchor_hdr) if "提交范围" in c)
            for ln in lines:
                if not ln.lstrip().startswith("|"):
                    continue
                cells = [c.strip() for c in ln.strip().strip("|").split("|")]
                if len(cells) <= col or cells == anchor_hdr:
                    continue
                if _is_sep_row(cells):
                    continue
                if "<sha>" in cells[col] or "首次" in cells[col]:
                    warnings.append(
                        f"{AUDIT_LEDGER} 的提交范围仍是占位符——首次审查完成后必须换成真实 sha，"
                        "否则下一轮算不出累积量"
                    )
                    break
        if "待填" in text:
            warnings.append(f"{AUDIT_LEDGER} 的「当前累积量」仍含「待填」——每次 S10 都要更新这几格")
        if "待定" in text and re.search(r"\|\s*结论\s*\|", text):
            pass  # 结论列用「待定」不算问题，不打扰

    if baseline.is_file():
        btext = baseline.read_text(encoding="utf-8", errors="replace")
        if "触角" not in btext:
            warnings.append(
                f"{AUDIT_BASELINE} 没有「触角」——只给维度名时 agent 会读一遍文档就写"
                "「未见异常」，等于没审。触角必须写成可执行动作（grep 什么 / 跑什么命令）"
            )
        if "不合格信号" not in btext:
            warnings.append(
                f"{AUDIT_BASELINE} 没有「不合格信号」判据——只给动作不给判据，结论无法判定"
            )
        if "变异" not in btext:
            warnings.append(
                f"{AUDIT_BASELINE} 未覆盖「变异抽验」（D8 测试有效性）——"
                "覆盖率只证明代码被执行，不证明结果被检查"
            )


def check_registry(root: Path, problems: list[str], warnings: list[str]) -> None:
    """版本号注册表（抢占制）：这是并行会话不抢同一个 tag 的唯一仲裁点。

    缺失只警告不报错——老项目没有这张表是正常的，它是并行协作才需要的东西。
    但一旦存在，格式必须能被脚本解析：状态列错位会让 claim 静默失效
    （读不到状态 → 以为号是空的 → 两人都占到同一个号），这比没表更危险。
    """
    doc = root / REGISTRY
    if not doc.is_file():
        warnings.append(
            f"未生成 {REGISTRY}：多会话/多 Agent 并行时会各自抢同一个版本号。"
            "单人顺序开发可忽略；要并行就补这张表并用 scripts/version-claim.sh 占号"
        )
        return

    text = doc.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()

    # 1. 找到占用表（表头含「占号时间」）
    hdr = -1
    for i, ln in enumerate(lines):
        if ln.lstrip().startswith("|") and "占号时间" in ln:
            hdr = i
            break
    if hdr < 0:
        problems.append(f"{REGISTRY} 找不到占用表（表头须含「占号时间」列）——claim 将无法登记")
        return

    # 2. 逐行解析数据行，校验列数与状态取值
    seen: dict[str, int] = {}
    tidx = hdr
    for i in range(hdr + 1, len(lines)):
        ln = lines[i]
        if not ln.lstrip().startswith("|"):
            break
        cells = [c.strip() for c in ln.strip().strip("|").split("|")]
        # 跳过 Markdown 表格的分隔行（|---|---|）：它不是数据行
        if all(re.fullmatch(r":?-{2,}:?", c) for c in cells if c):
            continue
        if len(cells) < 7:
            problems.append(f"{REGISTRY} 第 {i + 1} 行列数不足（需 7 列：版本/号段/状态/主题/负责人/占号时间/tag 提交）")
            continue
        ver, _, st = cells[0], cells[1], cells[2]
        if not re.fullmatch(r"v?\d+\.\d+\.\d+", ver):
            if "TODO" in ver:
                continue          # 模板占位行，未使用是正常的
            problems.append(f"{REGISTRY} 第 {i + 1} 行版本号格式不对：{ver}（须形如 vX.Y.Z）")
            continue
        if st not in ("claimed", "landed", "aborted"):
            problems.append(
                f"{REGISTRY} 第 {i + 1} 行状态列无法识别：{st!r}"
                "（只能是 claimed / landed / aborted；错位会让 claim 误判号是空的）"
            )
        key = ver if ver.startswith("v") else "v" + ver
        if key in seen:
            problems.append(f"{REGISTRY} 版本号重复：{key}（第 {seen[key] + 1} 行与第 {i + 1} 行）——号不能复用")
        else:
            seen[key] = i
        tidx = i

    if not seen:
        warnings.append(f"{REGISTRY} 占用表还没有任何登记（正常，尚未发版）")
        return

    # 3. landed 的号是否真有 tag、claimed 的是否已经偷偷打了 tag
    #    （只在本地能看到 tag 时才有意义；CI 的浅克隆可能没有 tag，故降级为警告）
    for ver, i in sorted(seen.items()):
        cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
        st = cells[2]
        if st == "landed" and not cells[6:7]:
            warnings.append(f"{REGISTRY} {ver} 标记 landed 但未记录 tag 提交")
        if st == "claimed" and cells[6:7] and cells[6] not in ("—", "-"):
            warnings.append(f"{REGISTRY} {ver} 仍是 claimed 却已有 tag 提交记录，应补 land")


def check_adoption(root: Path, warnings: list[str]) -> None:
    """接入盘点表：存在则校验结构。绿地项目不要求，缺失不提醒。"""
    doc = root / ADOPTION
    if not doc.is_file():
        return
    text = doc.read_text(encoding="utf-8")
    headings = [ln for ln in text.splitlines() if ln.startswith("#")]

    def has_heading(*keys: str) -> bool:
        return any(any(k in h for k in keys) for h in headings)

    if not has_heading("盘点"):
        warnings.append(f"{ADOPTION} 缺少「既有文档盘点」章节")
    if "去向" not in text:
        warnings.append(f"{ADOPTION} 缺少「去向」列——每个旧文档必须落到四选项之一")
    if not has_heading("业务流程") and "业务流程" not in text:
        warnings.append(f"{ADOPTION} 缺少「业务流程三角对照」（业务 → 文档 → 代码入口）")
    if "确认人" not in text:
        warnings.append(f"{ADOPTION} 缺少判废决议的「确认人」留痕列")
    # 只认表格单元格里的「待定」，避免正文里"禁用待定"这类措辞误报
    if re.search(r"\|\s*待定\s*\|", text):
        warnings.append(f"{ADOPTION} 仍含「待定」——判废必须落到四选项之一（保留/合并/改写/废弃）")


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify an engineering doc system skeleton")
    ap.add_argument("target", nargs="?", default=".", help="target project root directory")
    ap.add_argument("--mode", choices=["full", "lite"], default="full",
                    help="与 init_doc_system.py 的 --mode 保持一致（lite 不要求被跳过的目录）")
    args = ap.parse_args()

    root = Path(args.target).expanduser().resolve()
    if not root.is_dir():
        print(f"ERROR: not a directory: {root}", file=sys.stderr)
        return 2

    required = [r for r in REQUIRED if args.mode == "full" or r not in LITE_OPTIONAL]

    problems: list[str] = []
    warnings: list[str] = []

    for rel in required:
        if not (root / rel).is_file():
            problems.append(f"缺失必备文件: {rel}")

    agents = root / "AGENTS.md"
    if agents.is_file():
        text = agents.read_text(encoding="utf-8")
        lines = len(text.splitlines())
        if lines > AGENTS_MAX_LINES:
            warnings.append(
                f"AGENTS.md 有 {lines} 行，超过 {AGENTS_MAX_LINES} 行上限（应遵循地图而非手册，"
                "把只在特定阶段用得上的细节移到 docs/ 并在 §6 指路）"
            )
        for marker in ("## 0.", "## 6. 文档导航", "## 8.", "变更同步清单", "边界清单"):
            if marker not in text:
                warnings.append(f"AGENTS.md 缺少推荐章节: {marker}")

    check_context_budget(root, warnings)
    check_workflow(root, problems, warnings)
    check_readme_map(root, warnings)

    # 按台账判定项目形态：明确标了 ui=false 的，不再提醒视觉方案与资源目录。
    # 老骨架（无 ui 字段）按 None 处理——宁可提醒一次，也不假设它不涉界面。
    global _ABSENT_PATHS
    ui = manifest_ui(root)
    absent = list(LITE_ABSENT) if args.mode == "lite" else []
    if ui is False:
        absent += list(UI_ABSENT)
    _ABSENT_PATHS = tuple(absent)

    check_visual_spec(root, warnings, args.mode, ui)
    check_assets(root, problems, warnings, args.mode, ui)
    check_adoption(root, warnings)
    check_registry(root, problems, warnings)
    check_audit_ledger(root, warnings)
    check_manifest(root, problems, warnings)
    check_links(root, warnings)
    check_orphans(root, warnings)

    # 未替换占位符
    placeholder = 0
    todo_count = 0
    for md in root.rglob("*"):
        if md.is_dir() or md.suffix not in SOURCE_SUFFIXES or is_skipped(md):
            continue
        try:
            t = md.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        placeholder += len(re.findall(r"\{\{[A-Z_]+\}\}", t))
        todo_count += t.count("<!-- TODO -->")

    print(f"验收结果: {root}")
    print(f"  模式: {args.mode}")
    # 把形态也报出来：否则"没有视觉相关警告"到底是"补齐了"还是"根本不要求"，
    # 读报告的人分不清。
    print("  涉界面: " + {True: "是", False: "否（台账 ui=false，不校验视觉规范与资源目录）"}.get(
        ui, "未记录（按涉界面校验）"))
    missing = sum(1 for p in problems if p.startswith("缺失"))
    print(f"  必备文件: {len(required) - missing}/{len(required)}")
    print(f"  {{占位符}} 残留: {placeholder} 处 | <!-- TODO --> 标记: {todo_count} 处（需人工填充）")
    if problems:
        print("\n错误:")
        for p in problems:
            print(f"  ✗ {p}")
    if warnings:
        print("\n警告:")
        for w in warnings[:30]:
            print(f"  ! {w}")
        if len(warnings) > 30:
            print(f"  ... 另有 {len(warnings) - 30} 条")
    if not problems and not warnings:
        print("\n全部通过 ✓")
    elif not problems:
        print("\n骨架完整（有警告需人工确认）")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
