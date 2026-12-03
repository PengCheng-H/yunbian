#!/usr/bin/env python3
"""
从 doc-kit 模板在目标项目生成工程文档体系骨架。

用法：
  python3 init_doc_system.py <目标项目根目录> [--name 项目名] [--mode full|lite] [--force]

行为：
  - 复制 assets/doc-kit 下全部模板到目标项目，替换 {{PROJECT_NAME}} 等占位符。
  - 默认不覆盖已存在的同名文件（除非 --force）。
  - 只新增文件，不改动业务代码；--mode lite 时跳过 ADR / 审计 / 帮助手册 / 配置 / 发布记录 /
    视觉方案，并把指向这些未生成产物的相对链接降级为纯文本（避免生成即死链）。
  - 模板可用 {{#full}}…{{/full}} / {{#lite}}…{{/lite}} 条件块按模式保留不同表述，
    条件块须写在同一行内（整行条件块在丢弃时连换行一起去掉）。
  - 输出生成清单与 TODO 提示。
"""
from __future__ import annotations

import argparse
import posixpath
import re
import sys
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent / "assets" / "doc-kit"

LITE_SKIP = {
    "architecture/adr",
    "audit",
    "help",
    "config",
    "cicd/04-发布记录.md.tpl",
    "design/05-视觉方案.md.tpl",
}

# lite 模式下不会生成的产物（相对项目根）。指向这些位置的链接会被降级为纯文本，
# 否则生成的文档一落地就是死链（verify_doc_system.py 会全部报出来）。
LITE_SKIP_OUTPUTS = (
    "docs/config/",
    "docs/help/",
    "docs/audit/",
    "docs/architecture/adr/",
    "docs/cicd/04-发布记录.md",
    "docs/design/05-视觉方案.md",
)

LINK_RE = re.compile(r"\[([^\]]*)\]\(([^)]*)\)")
EXTERNAL_PREFIXES = ("http://", "https://", "#", "mailto:", "/", "file:")

LITE_NOTE = (
    "> **lite 模式**：本体系未生成 `config/`、`help/`、`audit/`、`architecture/adr/`、"
    "`cicd/04-发布记录.md`、`design/05-视觉方案.md`，文中相关条目已改写为 lite 下可执行的落点。"
    "需要时改用完整模式重跑，或从 `eng-doc-system` 模板单独补齐。\n"
)

# 模板条件块：{{#full}}...{{/full}} / {{#lite}}...{{/lite}}
# 整行只含一个条件块时，不匹配则整行删除（用于表格行）；行内使用时只替换片段。
MODE_BLOCK = re.compile(r"\{\{#(full|lite)\}\}(.*?)\{\{/\1\}\}")


def apply_mode(text: str, mode: str, where: str = "") -> str:
    """按模式裁掉条件块：保留与 mode 匹配的分支，丢弃另一支。

    - 整行条件块（如表格行）在丢弃时连换行一起去掉，避免表格被空行截断。
    - 行内条件块只替换片段本身。
    - 处理后仍有残留标记视为模板写错（未闭合 / 跨行），直接报错而非静默漏渲染。
    """
    out: list[str] = []
    for line in text.splitlines(keepends=True):
        body = line.strip()
        whole = MODE_BLOCK.fullmatch(body)
        if whole:
            if whole.group(1) != mode:
                continue
            line = line.replace(body, whole.group(2), 1)
        line = MODE_BLOCK.sub(lambda m: m.group(2) if m.group(1) == mode else "", line)
        out.append(line)

    result = "".join(out)
    if "{{#" in result or "{{/" in result:
        raise ValueError(f"模板条件块未闭合（条件块须写在同一行内）: {where}")
    return result


def _under(path: str, prefixes: tuple[str, ...]) -> bool:
    p = path.rstrip("/")
    for pre in prefixes:
        if p == pre.rstrip("/") or (pre.endswith("/") and p.startswith(pre)):
            return True
    return False


def degrade_lite_links(text: str, dst_rel: str) -> str:
    """把指向 lite 未生成产物的相对链接改为纯文本（保留标签文字）。"""
    base = posixpath.dirname(dst_rel)

    def repl(m: re.Match[str]) -> str:
        label, target = m.group(1), m.group(2).strip()
        if not target or target.startswith(EXTERNAL_PREFIXES) or " " in target:
            return m.group(0)
        resolved = posixpath.normpath(posixpath.join(base, target.split("#")[0]))
        return label if _under(resolved, LITE_SKIP_OUTPUTS) else m.group(0)

    return LINK_RE.sub(repl, text)


def insert_lite_note(text: str) -> str:
    """在首个一级标题之后插入 lite 说明，便于读者一眼看出哪些目录被跳过。"""
    lines = text.splitlines(keepends=True)
    for i, line in enumerate(lines):
        if line.startswith("# "):
            return "".join(lines[: i + 1]) + "\n" + LITE_NOTE + "".join(lines[i + 1 :])
    return LITE_NOTE + text


def main() -> int:
    ap = argparse.ArgumentParser(description="Initialize an engineering doc system from templates")
    ap.add_argument("target", help="target project root directory")
    ap.add_argument("--name", default=None, help="project name (default: target dir name)")
    ap.add_argument("--mode", choices=["full", "lite"], default="full")
    ap.add_argument("--force", action="store_true", help="overwrite existing files")
    args = ap.parse_args()

    target = Path(args.target).expanduser().resolve()
    if not target.is_dir():
        print(f"ERROR: target is not a directory: {target}", file=sys.stderr)
        return 2
    if not KIT.is_dir():
        print(f"ERROR: template kit missing: {KIT}", file=sys.stderr)
        return 2

    name = args.name or target.name
    created, kept, skipped = [], [], []

    for src in sorted(KIT.rglob("*")):
        if not src.is_file():
            continue
        rel = src.relative_to(KIT).as_posix()
        if args.mode == "lite" and any(rel.startswith(s) or rel == s for s in LITE_SKIP):
            skipped.append(rel)
            continue

        # _root/ 下的模板放项目根目录（AGENTS.md / DEPLOYMENT.md），
        # 其余全部放 docs/ 下，避免覆盖项目已有 README.md。
        if rel.startswith("_root/"):
            dst_rel = rel[len("_root/"):]
        else:
            dst_rel = "docs/" + rel
        if dst_rel.endswith(".tpl"):
            dst_rel = dst_rel[:-4]

        dst = target / dst_rel
        if dst.exists() and not args.force:
            kept.append(dst_rel)
            continue

        dst.parent.mkdir(parents=True, exist_ok=True)
        text = src.read_text(encoding="utf-8")
        try:
            text = apply_mode(text, args.mode, where=rel)
        except ValueError as exc:
            print(f"ERROR: {exc}", file=sys.stderr)
            return 2
        text = text.replace("{{PROJECT_NAME}}", name).replace("{{TARGET}}", name)
        if args.mode == "lite":
            text = degrade_lite_links(text, dst_rel)
            if dst_rel == "docs/README.md":
                text = insert_lite_note(text)
        dst.write_text(text, encoding="utf-8")
        created.append(dst_rel)

    print(f"工程文档体系已生成到: {target}")
    print(f"项目名: {name}   模式: {args.mode}")
    print(f"\n新建 {len(created)} 个文件:")
    for f in created:
        print(f"  + {f}")
    if kept:
        print(f"\n保留 {len(kept)} 个已存在文件（未覆盖，用 --force 强制）:")
        for f in kept:
            print(f"  = {f}")
    if skipped:
        print(f"\n模式 lite 跳过 {len(skipped)} 项:")
        for f in skipped:
            print(f"  - {f}")
    print("\n下一步：")
    print("  1. 填充 <!-- TODO --> 标记处（技术栈、命令、配置键、业务模块）。")
    print("  2. 按 AGENTS.md §7 登记设计与实际的偏离。")
    print("  3. 运行 verify_doc_system.py 验收。")
    print("  4. 需要在线阅读/知识库时，参考 skill 的 references/online-reading.md 与 knowledge-base.md。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
