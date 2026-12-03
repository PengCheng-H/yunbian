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
  6. AGENTS.md 行数与推荐章节
  7. 视觉方案（design/05-视觉方案.md）八节结构（缺失只报警告，兼容旧文档树）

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


def check_visual_spec(root: Path, warnings: list[str], mode: str = "full") -> None:
    spec = root / VISUAL_SPEC
    if not spec.is_file():
        # lite 有意不生成，不作为提醒项
        if mode == "full":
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
                warnings.append(f"断链: {md.relative_to(root)} -> {raw}")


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
        if lines > 220:
            warnings.append(f"AGENTS.md 有 {lines} 行，超过 200 行建议（应遵循地图而非手册）")
        for marker in ("## 0.", "## 6. 文档导航", "## 8.", "变更同步清单", "边界清单"):
            if marker not in text:
                warnings.append(f"AGENTS.md 缺少推荐章节: {marker}")

    check_workflow(root, problems, warnings)
    check_readme_map(root, warnings)
    check_visual_spec(root, warnings, args.mode)
    check_adoption(root, warnings)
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
