#!/usr/bin/env python3
"""
从 doc-kit 模板在目标项目生成工程文档体系骨架。

用法：
  python3 init_doc_system.py <目标项目根目录> [--name 项目名] [--mode full|lite] [--force]
  python3 init_doc_system.py <目标项目根目录> --audit          # 只读摸底，不写盘

行为：
  - 复制 assets/doc-kit 下全部模板到目标项目，替换 {{PROJECT_NAME}} 等占位符。
  - 默认不覆盖已存在的同名文件（除非 --force）。
  - --audit：存量项目接入的 A1 摸底。只读扫描既有 .md、代码模块、技术栈与 CI，
    输出盘点表草稿到 stdout（可重定向存盘），不创建/修改任何文件。
    处置决议（保留/合并/改写/废弃）必须人工判定，脚本不代劳。
  - 只新增文件，不改动业务代码；--mode lite 时跳过 ADR / 审计 / 帮助手册 / 配置 / 发布记录 /
    视觉方案，并把指向这些未生成产物的相对链接降级为纯文本（避免生成即死链）。
  - 模板可用 {{#full}}…{{/full}} / {{#lite}}…{{/lite}} 条件块按模式保留不同表述，
    条件块须写在同一行内（整行条件块在丢弃时连换行一起去掉）。
  - 输出生成清单与 TODO 提示。
"""
from __future__ import annotations

import argparse
import datetime
import json
import posixpath
import re
import sys
from pathlib import Path

SKILL_ROOT = Path(__file__).resolve().parent.parent
KIT = SKILL_ROOT / "assets" / "doc-kit"

# 生成物里的版本台账。记录"这套骨架是哪一版 skill 生成的"，
# 否则 skill 升级后无法判断某个项目的 docs 是否需要迁移——
# 只能看出 skill 副本旧了，看不出项目骨架过不过时。
MANIFEST_REL = "docs/.doc-system.json"


def skill_version() -> str:
    try:
        return (SKILL_ROOT / "VERSION").read_text(encoding="utf-8").strip()
    except OSError:
        return ""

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


def dst_rel_for(tpl_rel: str) -> str:
    """模板相对路径 → 生成后的相对路径（_root/ 放根目录，其余放 docs/，去掉 .tpl）。"""
    if tpl_rel.startswith("_root/"):
        dst_rel = tpl_rel[len("_root/"):]
    else:
        dst_rel = "docs/" + tpl_rel
    if dst_rel.endswith(".tpl"):
        dst_rel = dst_rel[:-4]
    return dst_rel


# ---------------------------------------------------------------- A1 摸底（只读）

SCAN_SKIP_DIRS = {
    ".git", ".hg", ".svn", ".workbuddy", ".idea", ".vscode",
    "node_modules", "dist", "build", "out", "target", "vendor",
    ".venv", "venv", "env", "__pycache__", ".next", ".nuxt", ".cache",
}

STACK_FILES = {
    "package.json": "Node / 前端",
    "pnpm-lock.yaml": "pnpm",
    "yarn.lock": "Yarn",
    "pyproject.toml": "Python",
    "requirements.txt": "Python",
    "Pipfile": "Python",
    "go.mod": "Go",
    "Cargo.toml": "Rust",
    "pom.xml": "Java (Maven)",
    "build.gradle": "Java/Kotlin (Gradle)",
    "composer.json": "PHP",
    "Gemfile": "Ruby",
    "Dockerfile": "容器化",
    "docker-compose.yml": "Compose",
}

CI_FILES = (".gitlab-ci.yml", "Jenkinsfile", ".circleci", "azure-pipelines.yml", ".travis.yml")

LINK_RE_AUDIT = re.compile(r"\[[^\]]*\]\(([^)#\s]+)\)")


def _scan_files(root: Path) -> list[Path]:
    out: list[Path] = []
    for p in root.rglob("*"):
        if p.is_file() and not any(part in SCAN_SKIP_DIRS for part in p.relative_to(root).parts):
            out.append(p)
    return out


def _referenced(root: Path, md_files: list[Path]) -> set[Path]:
    """哪些文件被其他 .md 的相对链接引用过（用于识别孤儿文档）。

    链接指向目录时（如 `./prd/`），该目录下的 README.md 视为被引用——
    这是本体系的索引惯例，否则每个子目录 README 都会被误报成孤儿。
    """
    refs: set[Path] = set()
    for md in md_files:
        try:
            text = md.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for raw in LINK_RE_AUDIT.findall(text):
            if raw.startswith(("http://", "https://", "mailto:", "file:", "/")):
                continue
            try:
                resolved = (md.parent / raw).resolve()
            except OSError:
                continue
            refs.add(resolved)
            if resolved.is_dir():
                refs.add(resolved / "README.md")
    return refs


def _render(tpl: Path, mode: str, name: str, dst_rel: str) -> str:
    """按模板渲染出一份预期产物，用于判断某文件是否「本体系生成且未被改动」。"""
    text = tpl.read_text(encoding="utf-8")
    text = apply_mode(text, mode, where=tpl.name)
    text = text.replace("{{PROJECT_NAME}}", name).replace("{{TARGET}}", name)
    if mode == "lite":
        text = degrade_lite_links(text, dst_rel)
        if dst_rel == "docs/README.md":
            text = insert_lite_note(text)
    return text


def _infer_names(target: Path) -> list[str]:
    """推断项目名候选：目录名 + 从既有 AGENTS.md / docs/README.md 标题反读。

    生成时可能用了 --name，与目录名不同；只用目录名比对会把所有产物误判成"已改动"。
    """
    names = [target.name]
    patterns = (
        ("AGENTS.md", re.compile(r"^#\s+AGENTS\.md\s*[—\-]\s*(.+?)\s*AI\s*编程助手指南")),
        ("docs/README.md", re.compile(r"^#\s+(.+?)\s*文档中心")),
    )
    for rel, pat in patterns:
        p = target / rel
        if not p.is_file():
            continue
        try:
            for line in p.read_text(encoding="utf-8", errors="replace").splitlines()[:10]:
                m = pat.match(line.strip())
                if m and m.group(1) not in names:
                    names.append(m.group(1))
        except OSError:
            continue
    return names


def _is_generated(path: Path, tpl: Path, dst_rel: str, names: list[str]) -> bool:
    try:
        actual = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return False
    for name in names:
        for mode in ("full", "lite"):
            try:
                if _render(tpl, mode, name, dst_rel) == actual:
                    return True
            except ValueError:
                continue
    return False


def _first_heading(path: Path) -> str:
    try:
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("#"):
                return line.lstrip("#").strip()[:40]
    except OSError:
        pass
    return ""


def run_audit(target: Path) -> int:
    """A1 摸底：只读扫描，输出盘点表草稿。不写任何文件。"""
    files = _scan_files(target)
    md_files = [p for p in files if p.suffix.lower() in (".md", ".mdx")]
    referenced = _referenced(target, md_files)
    tpl_by_output = {dst_rel_for(s.relative_to(KIT).as_posix()): s for s in KIT.rglob("*") if s.is_file()}
    names = _infer_names(target)

    stacks = [f"{label}（{name}）" for name, label in STACK_FILES.items() if (target / name).exists()]
    ci = [n for n in CI_FILES if (target / n).exists()]
    if (target / ".github/workflows").is_dir():
        ci.insert(0, ".github/workflows")

    dirs: dict[str, list[Path]] = {}
    for p in files:
        parts = p.relative_to(target).parts
        if len(parts) < 2:  # 根目录单文件（package.json 等）不算模块
            continue
        top = parts[0]
        if top == "docs" or top.startswith(".") or p.suffix.lower() in (".md", ".mdx"):
            continue
        dirs.setdefault(top, []).append(p)

    print(f"# {target.name} 接入盘点草稿（A1 摸底）\n")
    print("> 由 `init_doc_system.py --audit` 只读生成，**未创建或修改任何文件**。")
    print("> 处置决议（保留 / 合并 / 改写 / 废弃）须人工判定，脚本不代劳。\n")

    print("## 扫描概况\n")
    print("| 项 | 值 |")
    print("|---|---|")
    print(f"| 目标目录 | `{target}` |")
    print(f"| 既有 Markdown | {len(md_files)} 个 |")
    print(f"| 代码模块（顶层目录） | {len(dirs)} 个 |")
    print(f"| 技术栈信号 | {'、'.join(stacks) if stacks else '未识别'} |")
    print(f"| CI 配置 | {'、'.join(ci) if ci else '未发现'} |")
    already = (target / "docs/WORKFLOW.md").exists() and (target / "docs/README.md").exists()
    print(f"| 是否已接入过 | {'是（已有 docs/WORKFLOW.md）' if already else '否'} |")
    print()

    print("## 1. 既有文档盘点（草稿）\n")
    print("| # | 既有文件 | 行数 | 首标题 | 被索引引用 | 建议去向 |")
    print("|---|---|---|---|---|---|")
    rows: list[tuple[str, str]] = []  # (rel, 分类)
    for i, md in enumerate(sorted(md_files), 1):
        rel = md.relative_to(target).as_posix()
        n = len(md.read_text(encoding="utf-8", errors="replace").splitlines())
        head = _first_heading(md) or "—"
        ref = "是" if md.resolve() in referenced else "**否**"
        tpl = tpl_by_output.get(rel)
        if tpl is not None and _is_generated(md, tpl, rel, names):
            hint, key = "本体系生成（未改动，无需处置）", "generated"
        elif tpl is not None:
            hint, key = "**已改动**：与模板同名但内容不同，需人判废", "modified"
        elif "/" not in rel:
            hint, key = "项目根文档（不属 docs/ 体系，按需保留）", "root"
        elif md.resolve() not in referenced:
            hint, key = "**孤儿**：无索引引用，需人判废", "orphan"
        else:
            hint, key = "待判定", "ok"
        rows.append((rel, key))
        print(f"| {i} | `{rel}` | {n} | {head} | {ref} | {hint} |")
    if not md_files:
        print("| - | （无既有 Markdown） | - | - | - | - |")
    print()

    print("## 2. 代码模块（反推来源）\n")
    print("| 顶层目录 | 文件数 | 主要类型 | 反推落点 |")
    print("|---|---|---|---|")
    for d in sorted(dirs, key=lambda k: -len(dirs[k]))[:20]:
        ps = dirs[d]
        exts: dict[str, int] = {}
        for p in ps:
            exts[p.suffix.lower() or "(无)"] = exts.get(p.suffix.lower() or "(无)", 0) + 1
        top_ext = ", ".join(f"{k}×{v}" for k, v in sorted(exts.items(), key=lambda kv: -kv[1])[:3])
        print(f"| `{d}/` | {len(ps)} | {top_ext} | `architecture/01-系统架构.md` |")
    if not dirs:
        print("| （未发现代码目录） | - | - | - |")
    print()

    modified = [rel for rel, k in rows if k == "modified"]
    orphan = [rel for rel, k in rows if k == "orphan"]
    generated = [rel for rel, k in rows if k == "generated"]
    print("## 3. 需要你决定的事\n")
    if generated:
        print(f"- {len(generated)} 个文件与本体系模板完全一致 → 已接入且未改动，**无需处置**（`--force` 重跑才会覆盖）。")
    if modified:
        print(f"- **{len(modified)} 个文件与模板同名但内容已被改动** → 这是真实的双真源风险，逐个判定保留/合并/改写/废弃：")
        for rel in modified:
            print(f"  - `{rel}`")
    if orphan:
        print(f"- **{len(orphan)} 个文件无任何索引引用** → 接入后仍是孤儿，要么挂进索引（保留），要么并入他处（合并）：")
        for rel in orphan[:10]:
            print(f"  - `{rel}`")
        if len(orphan) > 10:
            print(f"  - ...另有 {len(orphan) - 10} 个")
    if not modified and not orphan:
        print("- 无改动冲突、无孤儿文档，可直接 `init` 后填 A2 盘点表。")
    print()
    print("## 4. 下一步\n")
    print("1. 把本表补全（含「去向」列）存为 `docs/adoption/00-接入盘点.md`，可先重定向：")
    print("   ```")
    print(f"   python3 init_doc_system.py {target} --audit > /tmp/adoption-draft.md")
    print("   ```")
    print("2. 跑 `init_doc_system.py` 生成骨架，把草稿并入盘点表。")
    print("3. 按 `references/adoption.md` 的 A3 由人确认判废决议，再执行 A4 反推。")
    print("4. `verify_doc_system.py` 校准，孤儿文档为 0 才算接入完成。")
    return 0


def write_manifest(target: Path, name: str, mode: str, created: list[str], kept: list[str],
                   force: bool = False) -> None:
    """写 docs/.doc-system.json，记录生成时的 skill 版本。

    语义：
      - version 是"这套骨架当前所处版本"。
      - --force 全量重生成 → version 更新为当前 skill 版本。
      - 不加 --force 且已有台账 → 保留原 version（骨架仍是旧版混着新补的文件），
        但在 history 里追加一条，注明本次只补了哪些、保留了多少，不做虚假升级。
    """
    path = target / MANIFEST_REL
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    cur = skill_version()

    old = None
    if path.is_file():
        try:
            old = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            old = None

    entry = {
        "version": cur,
        "mode": mode,
        "generated_at": now,
        "created": len(created),
        "kept": len(kept),
        "note": ("首次生成" if old is None
                 else ("force 全量重生成" if force else "增量补齐（未覆盖已存在文件）")),
    }

    if old is None:
        manifest = {"skill": "eng-doc-system", "project": name, "version": cur,
                    "mode": mode, "generated_at": now, "history": [entry]}
    else:
        manifest = dict(old)
        manifest["skill"] = "eng-doc-system"
        manifest.setdefault("project", name)
        if force:
            manifest["version"] = cur
            manifest["mode"] = mode
            manifest["generated_at"] = now
        hist = manifest.get("history")
        manifest["history"] = (hist if isinstance(hist, list) else []) + [entry]

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    ap = argparse.ArgumentParser(description="Initialize an engineering doc system from templates")
    ap.add_argument("target", help="target project root directory")
    ap.add_argument("--name", default=None, help="project name (default: target dir name)")
    ap.add_argument("--mode", choices=["full", "lite"], default="full")
    ap.add_argument("--force", action="store_true", help="overwrite existing files")
    ap.add_argument("--audit", action="store_true",
                    help="只读摸底：扫描既有文档/代码并输出盘点表草稿，不写任何文件")
    args = ap.parse_args()

    # 空路径防护：Path("") / Path(".") 都能 resolve 成当前目录，是合法目录，
    # 于是"目标存在"检查会放行，把骨架写进调用者的工作目录（实测真的发生过，
    # 一次测试把 16 个文件写进了仓库根）。这里必须先拦，且要拦得比 is_dir 早。
    raw = (args.target or "").strip()
    if raw in ("", ".", "./", ".\\"):
        print(
            "ERROR: 目标路径不能为空、不能是当前目录（. / ./）——\n"
            "       这会直接在调用者的工作目录里生成文档骨架。\n"
            "       请显式给出项目根目录，例如：init_doc_system.py /path/to/project",
            file=sys.stderr,
        )
        return 2

    target = Path(raw).expanduser().resolve()
    if not target.is_dir():
        print(f"ERROR: target is not a directory: {target}", file=sys.stderr)
        return 2

    # --audit 是只读摸底，必须在下面的写入防护之前放行：
    # 接入存量项目时的目标本来就是"某个项目的仓库根"，挡掉就没法用了。
    if args.audit:
        return run_audit(target)

    # 家目录 / 文件系统根：写进去会污染整台机器，无条件拒绝（不给 --force 例外，
    # 免得"覆盖已存在文件"这个开关被当成"我确定要写坏系统"用）。
    if target == Path.home().resolve() or target == Path(target.anchor):
        print(
            f"ERROR: 目标是家目录或文件系统根：{target}\n"
            "       几乎不可能是项目根，拒绝在此生成文档骨架。请改传具体项目目录。",
            file=sys.stderr,
        )
        return 2

    # skill 自身所在的仓库：往里生成等于把模板塞进自己的源码树（实测踩过一次，
    # 一次测试因空变量把 16 个文件写进了本仓库根目录）。
    if (target / "skills" / "eng-doc-system" / "SKILL.md").is_file():
        print(
            f"ERROR: 目标是 eng-doc-system skill 自身的仓库：{target}\n"
            "       这里已经是模板源头，不应再生成骨架。请指定别的项目目录。",
            file=sys.stderr,
        )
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
        dst_rel = dst_rel_for(rel)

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

    write_manifest(target, name, args.mode, created, kept, force=args.force)

    print(f"工程文档体系已生成到: {target}")
    print(f"项目名: {name}   模式: {args.mode}   skill 版本: {skill_version() or '?'}")
    print(f"版本台账: {MANIFEST_REL}")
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
    if kept:
        print("  0. ⚠️ 检测到既有文件（存量项目）：不要到此为止。先跑")
        print(f"     python3 init_doc_system.py {target} --audit")
        print("     按 references/adoption.md 的 A1–A5 完成盘点与判废，")
        print("     否则旧索引与新骨架并存，等于两份真源。")
    print("  1. 填充 <!-- TODO --> 标记处（技术栈、命令、配置键、业务模块）。")
    print("  2. 存量项目：填 docs/adoption/00-接入盘点.md，每个旧文档选定去向。")
    print("  3. 按 AGENTS.md §7 登记设计与实际的偏离。")
    print("  4. 运行 verify_doc_system.py 验收。")
    print("  5. 需要在线阅读/知识库时，参考 skill 的 references/online-reading.md 与 knowledge-base.md。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
