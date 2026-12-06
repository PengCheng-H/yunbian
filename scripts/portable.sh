#!/usr/bin/env bash
# 把 skill 摊平成**单文件 Markdown**，供不支持目录结构的宿主使用
# （Windsurf 的 .windsurfrules、GitHub Copilot 的 copilot-instructions.md、
#  以及任何"整份常驻 system prompt"的通道）。
#
# 用法：
#   ./scripts/portable.sh <skill-name|all>                      # 导出 combined 到 ./portable-out
#   ./scripts/portable.sh <skill-name|all> --format rules        # 纯规则版（无 frontmatter / 无附录分隔）
#   ./scripts/portable.sh <skill-name|all> --out <目录>          # 指定输出目录
#   ./scripts/portable.sh <skill-name|all> --max-chars 40000     # 超限则警告并 rc=1
#
# 退出码：0 成功（含"未超限"）／1 内容超限／2 参数或源错误。
#
# **能力边界（必须知道）**：单文件只能承载方法论（SKILL.md + references/）。
# assets/ 模板与 scripts/ 脚本无法内联——模板内联会丢掉占位符语义，脚本内联会变成
# 无法执行的死代码。导出文件会在附录里列出它们的存在与用途，需要时仍应回到目录形态。
# 这不是缺陷，是"渐进式披露"能在低配宿主上工作的必然取舍：低配宿主的代价就是要么
# 常驻全量上下文、要么丢掉按需加载，两者不可兼得。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

TARGET=""
FORMAT="combined"
OUT_DIR="$REPO_ROOT/portable-out"
MAX_CHARS=0
MAX_SEEN=0

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | sed '$d' | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --format)
      [ $# -ge 2 ] || { echo "error: --format 需要 combined 或 rules" >&2; exit 2; }
      case "$2" in
        combined|rules) FORMAT="$2"; shift 2 ;;
        *) { echo "error: 未知 format $2（可用: combined rules）" >&2; exit 2; } ;;
      esac ;;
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

mkdir -p "$OUT_DIR"

# 主体逻辑放在 python 里：要按 frontmatter 分界、按标题抽章节、估算 CJK 与 ASCII 混合的
# token 量，这些用 awk/sed 写会既难读又容易在边界处出错（换行、CRLF、代码块内的 ---）。
set +e
python3 - "$REPO_ROOT" "$SKILLS_DIR" "$TARGET" "$FORMAT" "$OUT_DIR" "$MAX_CHARS" <<'PY'
import datetime, os, re, sys
from pathlib import Path

repo, skills_dir, target, fmt, out_dir, max_chars = sys.argv[1:7]
max_chars = int(max_chars)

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
print(f"导出格式：{fmt}    输出目录：{out_dir}")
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