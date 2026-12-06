#!/usr/bin/env bash
# 把 skill 导出成**目标宿主能读的形态**。
#
# 支持 3 种输出：
#   combined — 单文件 Markdown，含 SKILL.md 正文 + 全部 references（通用/离线阅读）
#   rules    — 单文件纯规则，无附录分隔（Windsurf .windsurfrules / Copilot instructions）
#   cursor   — **目录形态**：每条规则一个 .mdc，带 frontmatter（Cursor .cursor/rules/）
#
# 用法：
#   ./scripts/portable.sh <skill-name|all>                            # combined → ./portable-out
#   ./scripts/portable.sh <skill-name|all> --format rules              # 纯规则单文件
#   ./scripts/portable.sh <skill-name|all> --format cursor             # → ./portable-out/cursor/*.mdc
#   ./scripts/portable.sh <skill-name|all> --format cursor --globs "docs/**/*.md,AGENTS.md"
#   ./scripts/portable.sh <skill-name|all> --out <目录>                # 指定输出目录
#   ./scripts/portable.sh <skill-name|all> --max-chars 40000           # 超限则警告并 rc=1
#
# 退出码：0 成功（含"未超限"）／1 内容超限或超行数／2 参数或源错误。
#
# **能力边界（必须知道）**：单文件只能承载方法论（SKILL.md + references/）。
# assets/ 模板与 scripts/ 脚本无法内联——模板内联会丢掉占位符语义，脚本内联会变成
# 无法执行的死代码。导出文件会在附录里列出它们的存在与用途，需要时仍应回到目录形态。
# 这不是缺陷，是"渐进式披露"能在低配宿主上工作的必然取舍：低配宿主的代价就是要么
# 常驻全量上下文、要么丢掉按需加载，两者不可兼得。
#
# **cursor 格式的特殊约定**（依据官方规则，写错会静默失效）：
#   ① 扩展名必须是 .mdc。放在 .cursor/rules/ 下的普通 .md 会被**静默忽略**，
#      没有任何报错——这是该宿主最常见的踩坑。
#   ② 单条规则官方建议 ≤500 行。所以这里**按主题拆分**（主体 + 每个 reference 一个文件），
#      而不是套一个大文件。超 500 行会警告并 rc=1。
#   ③ frontmatter 三字段决定触发方式：alwaysApply=true 每次注入；有 description 无 globs
#      由 Agent 判断；有 globs 且 alwaysApply=false 按文件匹配。本脚本默认产出
#      "有 description、无 globs、alwaysApply=false"= 智能判断模式，只在你显式给
#      --globs 时才切换为按文件匹配。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

TARGET=""
FORMAT="combined"
OUT_DIR="$REPO_ROOT/portable-out"
MAX_CHARS=0
MAX_SEEN=0
GLOBS=""
GLOBS_SEEN=0

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | sed '$d' | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --format)
      [ $# -ge 2 ] || { echo "error: --format 需要 combined、rules 或 cursor" >&2; exit 2; }
      case "$2" in
        combined|rules|cursor) FORMAT="$2"; shift 2 ;;
        *) { echo "error: 未知 format $2（可用: combined rules cursor）" >&2; exit 2; } ;;
      esac ;;
    --globs)
      [ $# -ge 2 ] || { echo "error: --globs 需要至少一个模式" >&2; exit 2; }
      case "$2" in
        '') { echo "error: --globs 不能为空" >&2; exit 2; } ;;
        *[![:space:]]*) ;;
        *) { echo "error: --globs 不能全是空白" >&2; exit 2; } ;;
      esac
      GLOBS="$2"; GLOBS_SEEN=1; shift 2 ;;
    --out)
      [ $# -ge 2 ] || { echo "error: --out 需要一个非空目录" >&2; exit 2; }
      case "$2" in
        '') { echo "error: --out 需要一个非空目录" >&2; exit 2; } ;;
        *[![:space:]]*) ;;
        *) { echo "error: --out 目录不能全是空白" >&2; exit 2; } ;;
      esac
      OUT_DIR="$2"; shift 2 ;;
    --max-chars)
      [ $# -ge 2 ] || { echo "error: --max-chars 需要一个正整数" >&2; exit 2; }
      case "$2" in
        ''|*[!0-9]*) { echo "error: --max-chars 需要一个正整数，收到 $2" >&2; exit 2; } ;;
      esac
      MAX_CHARS="$2"; MAX_SEEN=1; shift 2 ;;
    -*) { echo "error: 未知参数 $1" >&2; exit 2; } ;;
    *)
      [ -z "$TARGET" ] || { echo "error: 只能指定一个 skill 名" >&2; exit 2; }
      TARGET="$1"; shift ;;
  esac
done

[ -n "$TARGET" ] || { echo "error: 缺少 skill 名（可用: $(ls -1 "$SKILLS_DIR" 2>/dev/null | tr '\n' ' ') all）" >&2; exit 2; }
case "$TARGET" in
  *[![:space:]]*) ;;
  *) { echo "error: skill 名不能全是空白" >&2; exit 2; } ;;
esac
if [ "$TARGET" != "all" ] && [ ! -d "$SKILLS_DIR/$TARGET" ]; then
  echo "error: skill 不存在: ${TARGET}（可用: $(ls -1 "$SKILLS_DIR" 2>/dev/null | tr '\n' ' ')）" >&2
  exit 2
fi

# --globs 只对 cursor 格式有意义（它是 .mdc frontmatter 的字段）。
# 静默忽略会让用户以为规则按文件生效了，实际仍是智能判断——直接报错讲清楚。
if [ "$GLOBS_SEEN" -eq 1 ] && [ "$FORMAT" != "cursor" ]; then
  echo "error: --globs 只适用于 --format cursor（其余格式没有 frontmatter 去承载它）" >&2
  exit 2
fi

mkdir -p "$OUT_DIR"

# 主体逻辑放在 python 里：要按 frontmatter 分界、按标题抽章节、估算 CJK 与 ASCII 混合的
# token 量，这些用 awk/sed 写会既难读又容易在边界处出错（换行、CRLF、代码块内的 ---）。
set +e
python3 - "$REPO_ROOT" "$SKILLS_DIR" "$TARGET" "$FORMAT" "$OUT_DIR" "$MAX_CHARS" "$GLOBS" <<'PY'
import datetime, os, re, sys
from pathlib import Path

repo, skills_dir, target, fmt, out_dir, max_chars, globs = sys.argv[1:8]
max_chars = int(max_chars)

# Cursor 官方建议单条规则 ≤500 行。超了 AI 读取效率下降、也不好维护。
CURSOR_MAX_LINES = 500

def read(p):
    return Path(p).read_text(encoding="utf-8").replace("\r\n", "\n")

def split_fm(text):
    """切出 frontmatter 与正文。返回 (fm_text, body)。"""
    m = re.match(r"^---\n(.*?\n)---\n", text, re.S)
    if not m:
        return "", text
    return m.group(1), text[m.end():]

def fm_get(fm, key):
    m = re.search(rf"^{re.escape(key)}:[ ]*(.+)$", fm, re.M)
    return m.group(1).strip() if m else ""

def fm_meta(fm):
    """读 metadata 下的字段（块式），返回值。"""
    out = {}
    inmeta = False
    for line in fm.splitlines():
        if re.match(r"^metadata:[ ]*$", line):
            inmeta = True
            continue
        if inmeta and line and not line[0].isspace():
            inmeta = False
        if inmeta:
            m = re.match(r"^[ ]+([a-z0-9_-]+):[ ]*(.*)$", line)
            if m:
                out[m.group(1)] = m.group(2).strip()
    return out

def version_of(fm):
    v = fm_get(fm, "version")
    if v:
        return v
    return fm_meta(fm).get("version", "?")

def est_tokens(s):
    """粗估 token：CJK 按 1 字 ≈ 1 token，ASCII 按 4 字符 ≈ 1 token。
    精确值依赖各家 tokenizer，这里只用于给出量级预警，不声称精确。"""
    cjk = len(re.findall(r"[\u3400-\u9fff\u3000-\u303f\uff00-\uffef]", s))
    ascii_chars = len(s) - cjk
    return int(cjk + ascii_chars / 4)

def h1_of(body, fallback):
    for line in body.splitlines():
        if line.startswith("# "):
            return line[2:].strip()
    return fallback

def demote_headings(md, by=2):
    """把 Markdown 标题整体降级 by 级，跳过围栏代码块内的内容。
    为什么必须降级：references/*.md 正文里普遍以 `#` 开头，直接内联会让单文件出现
    多个同级 H1，文档层次被压平；附录 A 下的章节应当是主体的子级。
    ``` 里的 `#` 是代码或注释，不能当标题处理，否则会把脚本注释改成标题。"""
    out, fence = [], None
    for line in md.splitlines():
        s = line.lstrip()
        if fence is None and (s.startswith("```") or s.startswith("~~~")):
            fence = s[:3]
            out.append(line)
            continue
        if fence is not None:
            if s.startswith(fence):
                fence = None
            out.append(line)
            continue
        m = re.match(r"^(#{1,6})([ ]+)", line)
        if m:
            level = min(len(m.group(1)) + by, 6)
            out.append("#" * level + m.group(2) + line[m.end():])
        else:
            out.append(line)
    return "\n".join(out)

def cursor_desc(one_line, extra=""):
    """生成 .mdc 的 description。

    官方规定：description 是 Agent 判断要不要加载这条规则的唯一依据，所以必须
    同时说明**做什么**与**何时用**，不能只写标题。单行且去掉换行（YAML 里
    未加引号的多行会把冒号当键）。extra 用于把 reference 的定位补进去。
    """
    s = one_line.strip().replace("\n", " ")
    # 去掉首部 H1 标记与多余空格
    s = re.sub(r"^#+\s*", "", s)
    s = re.sub(r"\s+", " ", s)
    if extra:
        s = f"{s}（{extra.strip()}）"
    # YAML 里冒号可能被误解析；description 用引号包起来最稳
    return s.replace('"', "'")[:400]


def export_cursor(name, src, body, fm, ver, title, ref_files, assets, scripts, stamp):
    """Cursor 目录形态导出：主体 + 每条 reference 各一个 .mdc。"""
    out_root = Path(out_dir) / "cursor"
    out_root.mkdir(parents=True, exist_ok=True)
    written, over = [], []

    # 主体规则：description 取 SKILL.md 自己的 description（它本来就是"做什么+何时用"），
    # 这正是 Cursor 需要的形式，不需要另编一句。
    main_desc = fm_get(fm, "description") or title
    main_body = body.strip()
    # 主体规则自己不加 H1 以外的层级改动；.mdc 允许 H1
    main_doc = make_mdc(name, ver, main_desc, main_body, stamp)
    p = out_root / f"{name}.mdc"
    p.write_text(main_doc, encoding="utf-8")
    n_lines = len(main_doc.splitlines())
    written.append((p, n_lines))
    if n_lines > CURSOR_MAX_LINES:
        over.append((p, n_lines))

    # 每条 reference 一个规则：它们本就是"按场景查阅"的单元，对应 Cursor 的智能判断模式。
    # 这条映射是自然的：references 的渐进式披露 == Cursor 的 agent-requested。
    for rf in ref_files:
        rtext = read(rf).strip()
        rbody = demote_headings(rtext, by=1)  # 降一级，避免与主体规则 H1 抢层级
        # reference 首行的 H1 拿来当规则标题，正文去掉那一行避免重复
        rtitle = h1_of(rtext, rf.stem)
        lines = rbody.splitlines()
        if lines and lines[0].startswith("## "):
            lines = lines[1:]
            while lines and not lines[0].strip():
                lines = lines[1:]
        rbody2 = "\n".join(lines).strip()
        rdesc = cursor_desc(rtitle, extra=f"{name} 的方法论细则，详见 references/{rf.name}")
        doc = make_mdc(name, ver, rdesc, rbody2, stamp, slug=rf.stem)
        p = out_root / f"{name}--{rf.stem}.mdc"
        p.write_text(doc, encoding="utf-8")
        n = len(doc.splitlines())
        written.append((p, n))
        if n > CURSOR_MAX_LINES:
            over.append((p, n))

    # 资源未内联的说明：写进 README，不混进规则正文（规则里塞元信息会稀释指令）
    readme = []
    readme.append(f"# {title} · Cursor 规则导出")
    readme.append("")
    readme.append(f"由 `portable.sh` 从 `{name}@{ver}` 导出（{stamp}）。")
    readme.append("")
    readme.append("## 怎么用")
    readme.append("")
    readme.append("把同目录下的 `*.mdc` 复制到项目的 `.cursor/rules/`：")
    readme.append("")
    readme.append("```bash")
    readme.append(f"mkdir -p <项目>/.cursor/rules && cp {out_root.name}/*.mdc <项目>/.cursor/rules/")
    readme.append("```")
    readme.append("")
    readme.append("**注意扩展名必须是 `.mdc`**：`.cursor/rules/` 下的普通 `.md` 会被 Cursor **静默忽略**，")
    readme.append("没有任何报错。这是该宿主最常见的失效原因。")
    readme.append("")
    readme.append("## 触发方式")
    readme.append("")
    if globs:
        readme.append(f"- 已设置 `globs: [{globs}]` + `alwaysApply: false` → **按文件匹配**（Apply to Specific Files）。")
        readme.append("- 只有当匹配的文件出现在上下文里时才会附加。")
    else:
        readme.append("- 默认 `alwaysApply: false` + 有 `description` 无 `globs` → **智能判断**（Apply Intelligently）。")
        readme.append("- Cursor 读 description 自行决定是否加载。若想改按文件匹配，用 `--globs` 重新导出。")
    readme.append("- 若希望每次都注入，把某条规则的 `alwaysApply` 改成 `true`；但每条常驻规则都在消耗每次对话的上下文，慎用。")
    readme.append("")
    readme.append(f"## 未内联的资源（单文件/单规则无法承载）")
    readme.append("")
    if assets:
        readme.append(f"- **assets/**（{len(assets)} 个）：模板与占位符。Cursor 规则无法承载模板语义，")
        readme.append("  需要时请用目录形态装到支持按需加载的宿主，或直接参考源仓库。")
    if scripts:
        readme.append(f"- **scripts/**（{len(scripts)} 个）：可执行脚本，内联即死代码。")
    if not (assets or scripts):
        readme.append("- 无。本 skill 为纯方法论，规则导出即完整可用。")
    readme.append("")
    readme.append(f"> 恢复完整能力：`./scripts/install.sh {name} --host cursor`（或 `--host <支持目录的宿主>`）。")
    (out_root / "README.md").write_text("\n".join(readme) + "\n", encoding="utf-8")

    for p, n in written:
        flag = "✗" if n > CURSOR_MAX_LINES else "✓"
        print(f"  {flag} {name}@{ver} -> {p}  ({n} 行)")
    print(f"    共 {len(written)} 条规则 + README；上限 {CURSOR_MAX_LINES} 行/条")
    if over:
        detail = "; ".join(f"{p.name}={n}行" for p, n in over)
        print(f"    超行数：{detail}")
        return ("over", detail)
    return ("ok", "")


def make_mdc(name, ver, desc, body, stamp, slug=""):
    lines = ["---"]
    lines.append(f'description: "{desc}"')
    if globs:
        g = [x.strip() for x in globs.split(",") if x.strip()]
        lines.append("globs: [" + ", ".join(f'"{x}"' for x in g) + "]")
    lines.append("alwaysApply: false")
    lines.append("---")
    lines.append("")
    src_note = f"{name}@{ver}"
    if slug:
        src_note += f" · references/{slug}.md"
    lines.append(f"<!-- 由 portable.sh 从 {src_note} 导出（{stamp}）。请勿手改；改源 skill 后重新导出。 -->")
    lines.append("")
    lines.append(body.strip())
    lines.append("")
    return "\n".join(lines)


def export_one(name):
    src = Path(skills_dir) / name
    skill_md = src / "SKILL.md"
    if not skill_md.is_file():
        return ("error", f"  ✗ {name}：缺 SKILL.md")
    text = read(skill_md)
    fm, body = split_fm(text)
    ver = version_of(fm)
    title = h1_of(body, name)

    refs_dir = src / "references"
    ref_files = sorted(refs_dir.glob("*.md")) if refs_dir.is_dir() else []
    assets = sorted(p for p in (src / "assets").rglob("*") if p.is_file()) if (src / "assets").is_dir() else []
    scripts = sorted(p for p in (src / "scripts").glob("*") if p.is_file()) if (src / "scripts").is_dir() else []

    parts = []
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    if fmt == "cursor":
        # Cursor 分支：每条规则一个 .mdc，按主题拆分。
        # 不拆的话 eng-doc-system 会产出 500+ 行的单条规则，正好踩中官方上限。
        return export_cursor(name, src, body, fm, ver, title, ref_files, assets, scripts, stamp)
    if fmt == "rules":
        parts.append(f"<!-- 由 portable.sh 从 {name}@{ver} 导出的单文件规则版（{stamp}）。请勿手改。 -->")
        parts.append("")
        parts.append(body.strip())
        for rf in ref_files:
            parts.append("")
            parts.append(f"<!-- ===== references/{rf.name} ===== -->")
            parts.append("")
            parts.append(demote_headings(read(rf).strip(), by=1))
    else:
        parts.append(f"<!-- portable.sh 导出：{name}@{ver}｜{stamp}｜格式 combined -->")
        parts.append("")
        parts.append(f"> 单文件导出：{title}（{name}@{ver}），含 SKILL.md 正文与 {len(ref_files)} 份 references。")
        if assets or scripts:
            parts.append("> `assets/` 与 `scripts/` **未内联**（见文末附录 B），需要模板或脚本时请使用目录形态。")
        parts.append("")
        # 不再自己补一个 `# 标题`：SKILL.md 正文首行本来就是同名 H1，
        # 补了会出现两个相同的一级标题（实测导出结果里一眼可见）。
        parts.append(body.strip())
        if ref_files:
            parts.append("")
            parts.append("---")
            parts.append("")
            parts.append("# 附录 A · 方法论细则（references/）")
            for i, rf in enumerate(ref_files, 1):
                parts.append("")
                parts.append(f"## A{i}. {rf.stem}")
                parts.append("")
                parts.append(f"<sub>来源：`references/{rf.name}`</sub>")
                parts.append("")
                parts.append(demote_headings(read(rf).strip()))
        parts.append("")
        parts.append("---")
        parts.append("")
        parts.append("# 附录 B · 未内联的资源")
        parts.append("")
        if ref_files:
            parts.append(f"- **references/**（{len(ref_files)} 份）：已全部内联于附录 A。")
        if assets:
            parts.append(f"- **assets/**（{len(assets)} 个文件）：模板与占位符，单文件无法承载语义，需保留目录。")
            for p in assets[:8]:
                parts.append(f"  - `assets/{p.relative_to(src / 'assets').as_posix()}`")
            if len(assets) > 8:
                parts.append(f"  - …另有 {len(assets) - 8} 个")
        if scripts:
            parts.append(f"- **scripts/**（{len(scripts)} 个）：可执行脚本，内联即死代码，需保留目录。")
            for p in scripts:
                parts.append(f"  - `scripts/{p.name}`")
        if not (assets or scripts):
            parts.append("- 无。本 skill 为纯方法论，单文件即完整可用。")
        parts.append("")
        parts.append("> 恢复完整能力：`./scripts/install.sh <skill> --host <宿主>` 装回目录形态。")

    doc = "\n".join(parts) + "\n"
    if fmt == "rules":
        out_name = f"{name}.rules.md"
    else:
        out_name = f"{name}.md"
    out_path = Path(out_dir) / out_name
    out_path.write_text(doc, encoding="utf-8")

    tokens = est_tokens(doc)
    status = "ok"
    note = ""
    if max_chars and len(doc) > max_chars:
        status = "over"
        note = f"  超限：{len(doc)} 字符 > --max-chars {max_chars}"
    print(f"  {'✗' if status == 'over' else '✓'} {name}@{ver} -> {out_path}")
    print(f"    {len(doc)} 字符 / 约 {tokens} token / {len(ref_files)} 份 references{note}")
    return (status, note)

names = sorted(p.name for p in Path(skills_dir).iterdir() if p.is_dir()) if target == "all" else [target]
fmt_label = {"combined": "单文件合集", "rules": "单文件纯规则", "cursor": "Cursor .mdc 目录"}[fmt]
print(f"导出格式：{fmt}（{fmt_label}）    输出目录：{out_dir}")
worst = "ok"
for n in names:
    st, _ = export_one(n)
    if st == "over":
        worst = "over"
    elif st == "error" and worst == "ok":
        worst = "error"
sys.exit(0 if worst == "ok" else (1 if worst == "over" else 2))
PY
RC=$?
set -e

echo ""
if [ "$RC" -eq 0 ]; then
  echo "完成。"
elif [ "$RC" -eq 1 ]; then
  echo "完成，但内容超过上限。" >&2
  echo "  常驻式宿主（Windsurf / Copilot instructions）每次提示都会整份载入，" >&2
  echo "  超限会挤占真实任务的上下文。建议：改用目录形态装到支持按需加载的宿主，" >&2
  echo "  或只导出最必要的 skill、把细则留在 references 里按需查阅。" >&2
else
  echo "失败：源 skill 有问题（见上）。" >&2
fi
exit "$RC"