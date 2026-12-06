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
# H1 只能有 3 个：主体 + 附录 A + 附录 B
h1="$(grep -c '^# ' "$T/c/code-review.md")"
chk 3 "$h1" "H1 恰好 3 个（主体 + 两个附录）"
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

echo ""
echo "portable 测试：$pass 通过，$fail 失败"
[ "$fail" = "0" ]