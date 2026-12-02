#!/usr/bin/env python3
"""
从 doc-kit 模板在目标项目生成工程文档体系骨架。

用法：
  python3 init_doc_system.py <目标项目根目录> [--name 项目名] [--mode full|lite] [--force]

行为：
  - 复制 assets/doc-kit 下全部模板到目标项目，替换 {{PROJECT_NAME}} 等占位符。
  - 默认不覆盖已存在的同名文件（除非 --force）。
  - 只新增文件，不改动业务代码；--mode lite 时跳过 ADR / 审计 / 帮助手册 / 独立站点。
  - 输出生成清单与 TODO 提示。
"""
from __future__ import annotations

import argparse
import re
import shutil
import sys
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent / "assets" / "doc-kit"

LITE_SKIP = {"architecture/adr", "audit", "help", "config", "cicd/04-发布记录.md.tpl"}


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
        text = text.replace("{{PROJECT_NAME}}", name).replace("{{TARGET}}", name)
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
