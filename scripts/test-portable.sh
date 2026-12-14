#!/usr/bin/env bash
# portable.sh 的回归测试：全程输出到临时目录，不碰仓库。
#
# 用法：./scripts/test-portable.sh
#
# 覆盖三条最容易被改坏、且坏了不容易发现的契约：
#   ① **结构**：单文件的 H1 只能来自主体与附录，references 内联必须降级——
#      否则导出文件层次被压平，人读着像一堆平级章节，AI 也分不清主次。
#   ② **诚实**：未内联的 assets/scripts 必须在附录 B 明写出来。假装"全都在里面"
#      会让用户拿去用之后才发现模板缺失，这是导出型工具最常见的失信方式。
#   ③ **边界**：--max-chars 超限必须 rc=1 而不是 rc=0——常驻式宿主会被撑爆，
#      静默成功等于把问题留给用户在现场发现。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2" 2>/dev/null; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
no()  { if grep -q -- "$1" "$2" 2>/dev/null; then echo "  ✗ $3"; fail=$((fail+1)); else echo "  ✓ $3"; pass=$((pass+1)); fi; }
exists() { if [ -f "$1" ]; then echo "  ✓ $2"; pass=$((pass+1)); else echo "  ✗ $2（缺 $1）"; fail=$((fail+1)); fi; }

echo "== 1. 参数防护（动文件之前拒绝）=="
bash "$SRC/scripts/portable.sh" >"$T/1.log" 2>&1; chk 2 $? "缺 skill 名 rc=2"
bash "$SRC/scripts/portable.sh" notexist >"$T/2.log" 2>&1; chk 2 $? "skill 不存在 rc=2"
has "可用:" "$T/2.log" "列出可用 skill"
bash "$SRC/scripts/portable.sh" code-review --format pdf >"$T/3.log" 2>&1; chk 2 $? "未知 format rc=2"
has "combined rules" "$T/3.log" "错误里列出可用格式"
bash "$SRC/scripts/portable.sh" code-review --max-chars abc >"$T/4.log" 2>&1; chk 2 $? "非数字 max-chars rc=2"
bash "$SRC/scripts/portable.sh" code-review --out "" >"$T/5.log" 2>&1; chk 2 $? "空 out rc=2"
bash "$SRC/scripts/portable.sh" a b >"$T/6.log" 2>&1; chk 2 $? "两个 skill 名 rc=2"
bash "$SRC/scripts/portable.sh" --help >"$T/7.log" 2>&1; chk 0 $? "--help rc=0"
has "退出码" "$T/7.log" "帮助说明退出码语义"
[ -d "$SRC/portable-out" ] && { echo "  ✗ 参数错误却创建了输出目录"; fail=$((fail+1)); } \
  || { echo "  ✓ 参数错误不创建输出目录"; pass=$((pass+1)); }

echo "== 2. combined 导出的结构与诚实性 =="
bash "$SRC/scripts/portable.sh" code-review --out "$T/c" >"$T/c.log" 2>&1; chk 0 $? "导出 rc=0"
exists "$T/c/code-review.md" "产出 code-review.md"
has "portable.sh 导出：code-review@" "$T/c/code-review.md" "带来源与版本文档头"
# H1 只能有 3 个：主体 + 附录 A + 附录 B。
# **必须排除围栏代码块内的 `#`**：shell 注释以 `#` 开头，`grep '^# '` 会把它们
# 全数成标题——实测多算出 7 个，于是这条断言在实现完全正确时也恒红。
# 断言口径必须与实现口径一致，否则红的是测试本身。
h1="$(awk '
  /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
  !fence && /^# / { n++ }
  END { print n + 0 }
' "$T/c/code-review.md")"
chk 3 "$h1" "H1 恰好 3 个（主体 + 两个附录，不计代码块内）"
# 反向：代码块内的 `# 注释` 必须原样保留，不能被降级成标题
has '^# 1\. 这段时间基线动过哪些文件' "$T/c/code-review.md" "代码块内的 # 注释未被误降级"
# references 内联后不得残留同级 H1
has '^## A1\. ' "$T/c/code-review.md" "附录 A 章节用 H2"
# 诚实性：assets 必须被明写为未内联
has 'assets/.*未内联\|未内联.*assets' "$T/c/code-review.md" "明写 assets 未内联"
has 'REVIEW-记录' "$T/c/code-review.md" "列出未内联的具体模板名"
has 'install.sh.*--host' "$T/c/code-review.md" "给回目录形态的路径"

echo "== 3. 代码块内的 # 不得被当成标题降级 =="
bash "$SRC/scripts/portable.sh" release-ops --out "$T/r" >/dev/null 2>&1
# release-ops 的 references 里有 `# 回滚也走幂等发版脚本` 这类 shell 注释
if grep -q '^# 回滚也走幂等发版脚本' "$T/r/release-ops.md"; then
  echo "  ✓ 代码块内注释未被改成标题"; pass=$((pass+1))
else
  echo "  ✗ 代码块内的 # 被误当标题处理（或内容丢失）"; fail=$((fail+1))
fi

echo "== 4. rules 格式 =="
bash "$SRC/scripts/portable.sh" code-review --format rules --out "$T/rl" >"$T/rl.log" 2>&1; chk 0 $? "rules rc=0"
exists "$T/rl/code-review.rules.md" "产出 .rules.md"
no '^# 附录 A' "$T/rl/code-review.rules.md" "rules 版不切附录"
has 'references/checklist.md' "$T/rl/code-review.rules.md" "rules 版带来源标记"
[ -f "$T/rl/code-review.md" ] && { echo "  ✗ rules 版仍产出了 combined 文件"; fail=$((fail+1)); } \
  || { echo "  ✓ rules 版不产 combined 文件"; pass=$((pass+1)); }

echo "== 5. --max-chars 超限必须 rc=1 =="
bash "$SRC/scripts/portable.sh" code-review --max-chars 1000 --out "$T/mc" >"$T/mc.log" 2>&1; chk 1 $? "超限 rc=1"
has "超限" "$T/mc.log" "输出说明超限"
has "常驻" "$T/mc.log" "给出后果解释"
bash "$SRC/scripts/portable.sh" code-review --max-chars 999999 --out "$T/mc2" >"$T/mc2.log" 2>&1; chk 0 $? "未超限 rc=0"

echo "== 6. all 导出全部 skill，且体积被如实报出 =="
bash "$SRC/scripts/portable.sh" all --out "$T/all" >"$T/all.log" 2>&1; chk 0 $? "all rc=0"
n="$(ls -1 "$T/all"/*.md 2>/dev/null | wc -l | tr -d ' ')"
[ "$n" -ge 3 ] && { echo "  ✓ 导出 $n 个 skill"; pass=$((pass+1)); } \
  || { echo "  ✗ 只导出了 $n 个"; fail=$((fail+1)); }
has "token" "$T/all.log" "报出 token 估算"
has "份 references" "$T/all.log" "报出内联份数"

echo "== 7. cursor 格式：必须 .mdc + frontmatter 可解析 + 按主题拆分 =="
# 这三条都是「安静失效」型：扩展名错了 Cursor 静默忽略、frontmatter 坏了规则不触发、
# 不拆分则超 500 行上限。任何一条坏了，用户都收不到报错，只会觉得"规则没生效"。
bash "$SRC/scripts/portable.sh" all --format cursor --out "$T/cur" >"$T/cur.log" 2>&1
chk 0 $? "cursor 导出 rc=0"
[ -d "$T/cur/cursor" ] && { echo "  ✓ 产出 cursor/ 目录"; pass=$((pass+1)); } \
  || { echo "  ✗ 缺 cursor/ 目录"; fail=$((fail+1)); }
exists "$T/cur/cursor/README.md" "产出使用说明 README"
# 绝不能出现 .md（会被 Cursor 静默忽略），只能有 .mdc + README.md
md_rule="$(find "$T/cur/cursor" -maxdepth 1 -name '*.md' ! -name 'README.md' | wc -l | tr -d ' ')"
chk 0 "$md_rule" "规则文件里没有 .md（否则被 Cursor 静默忽略）"
# 每条 reference 都要有自己的规则文件
for s in checklist review-levels traceability; do
  exists "$T/cur/cursor/code-review--$s.mdc" "code-review 拆分出 $s.mdc"
done
# frontmatter 必须能被 YAML 解析，且字段合规
python3 - "$T/cur/cursor" <<'PY'
import re, sys, pathlib
try:
    import yaml
except ImportError:
    print("  ! 未装 pyyaml，跳过 frontmatter 解析断言"); sys.exit(0)
bad = 0
files = sorted(pathlib.Path(sys.argv[1]).glob("*.mdc"))
assert files, "没有生成任何 .mdc"
for f in files:
    t = f.read_text(encoding="utf-8")
    m = re.match(r"^---\n(.*?\n)---\n", t, re.S)
    if not m:
        print(f"  ✗ {f.name}: 无 frontmatter"); bad += 1; continue
    d = yaml.safe_load(m.group(1))
    if not isinstance(d, dict) or not isinstance(d.get("description"), str) or not d["description"].strip():
        print(f"  ✗ {f.name}: description 缺失"); bad += 1
    elif d.get("alwaysApply") is not False:
        print(f"  ✗ {f.name}: alwaysApply 应为 false"); bad += 1
    elif "globs" in d and not isinstance(d["globs"], list):
        print(f"  ✗ {f.name}: globs 应为列表"); bad += 1
    if bad:
        break
print(f"  {'✓' if bad == 0 else '✗'} {len(files)} 个 .mdc frontmatter 全部合规")
sys.exit(1 if bad else 0)
PY
[ $? -eq 0 ] && pass=$((pass+1)) || fail=$((fail+1))
# 行数上限
over="$(awk -F'[()]' '/-> .*\.mdc/ {print $2}' "$T/cur.log" | sed 's/ 行//' | awk '$1>500' | wc -l | tr -d ' ')"
chk 0 "$over" "没有规则超过 500 行（Cursor 官方上限）"
has "条规则" "$T/cur.log" "报出规则条数"

echo "== 8. --globs 只对 cursor 生效，且写进 frontmatter =="
bash "$SRC/scripts/portable.sh" code-review --globs "docs/**/*.md" >"$T/g-bad.log" 2>&1; chk 2 $? "非 cursor 格式用 --globs rc=2"
has "只适用于" "$T/g-bad.log" "错误解释清楚原因"
bash "$SRC/scripts/portable.sh" code-review --format cursor --globs "docs/**/*.md,AGENTS.md" --out "$T/g" >"$T/g.log" 2>&1
chk 0 $? "cursor + --globs rc=0"
has 'globs: \["docs/\*\*/\*.md", "AGENTS.md"\]' "$T/g/cursor/code-review.mdc" "globs 写进 frontmatter"
has 'alwaysApply: false' "$T/g/cursor/code-review.mdc" "globs 模式仍保持 alwaysApply=false"
# 不写 globs 时走智能判断（有 description、无 globs）
no '^globs:' "$T/cur/cursor/code-review.mdc" "缺省不写 globs（智能判断模式）"

echo ""
echo "portable 测试：$pass 通过，$fail 失败"
[ "$fail" = "0" ]