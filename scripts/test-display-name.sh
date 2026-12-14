#!/usr/bin/env bash
# 展示名（市场卡面大标题）一致性的回归测试。
#
# 用法：./scripts/test-display-name.sh
#
# 为什么单独测：verify.sh 里那段断言只在**正常状态下不报警**时才证明不了什么。
# 真正要保证的是「两处漂移时会红」。本测试用临时副本注入四种缺陷，
# 逐一确认断言点名报错——这就是本仓库「只跑绿不算验证」的口径。
#
# 覆盖：
#   ① marketplace 的 displayName 与 SKILL.md 的 display_name_zh 不一致 → 必须红
#   ② SKILL.md 缺 display_name_zh → 必须红（否则市场卡片没有中文标题）
#   ③ SKILL.md 缺 display_name_en → 必须红
#   ④ marketplace 缺 displayName → 必须红（会静默回退成英文 name）
#   ⑤ 正常态 → 必须绿，且不误报
#
# 实现方式：把 verify.sh 里「5b. 市场分发资产」那一段原样抽出来，在临时
# 假仓库上跑。**抽段的结束锚点不能写死注释措辞**——写死的话日后一改标题，
# sed 就一路抓到文件尾，把上千行无关代码混进来执行，断言集体错乱。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2" 2>/dev/null; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
hasnt() { if grep -q -- "$1" "$2" 2>/dev/null; then echo "  ✗ $3"; fail=$((fail+1)); else echo "  ✓ $3"; pass=$((pass+1)); fi; }

# ---- 从 verify.sh 抽出「marketplace 检查」这一段 ----
# 只抽 `echo "== 市场分发资产 =="` 到它对应 `if` 的闭合 `fi` 为止，
# **不要把 §5b 整段抽过来**：后半截是 pack-skill.sh 的检查，它会真的
# 打一个 zip 出来，在假仓库上必然失败，于是 runner 恒 rc=1
# （实测：正常态被判红，四条注入也被 rc 弄乱成 rc=2）。
# 同样也不要锚段落标题的措辞，只锚这两处结构性标记。
awk '/^echo "== 市场分发资产 =="/{j=1} j{print} j && /^fi$/{exit}' \
  "$SRC/scripts/verify.sh" > "$T/mk.sh"

if [ ! -s "$T/mk.sh" ]; then
  echo "  ✗ 未能从 verify.sh 抽出 marketplace 检查块（锚点失配）"
  echo "== 结果：0 通过 / 1 失败 =="; exit 1
fi

# 抽出来的片段要能独立运行：给它补上依赖的变量与函数。
# 注意 `fail()` 在 verify.sh 里只累加计数、**不改退出码**（退出码由文件末尾
# 统一按 FAIL 决定）。抽段时若只复刻 `fail()` 而不复刻「累加一次」这层，
# 断言就会变成「报了红却 rc=0」——这正是本测试第一次跑出来的 4 条假绿。
# 所以 runner 里 fail() 必须同时累加，才等价于 verify.sh 的最终语义。
{
  cat <<'RUNNER'
#!/usr/bin/env bash
set -uo pipefail
REPO_ROOT="$1"; SKILLS_DIR="$REPO_ROOT/skills"
FAIL=0
fail() { echo "  ✗ $*"; FAIL=$((FAIL+1)); }
ok()   { echo "  ✓ $*"; }
RUNNER
  cat "$T/mk.sh"
  echo 'exit $FAIL'
} > "$T/run.sh"

# 造一个最小假仓库：两个 skill，展示名齐全
setup_repo() {
  rm -rf "$T/repo"; mkdir -p "$T/repo/skills/alpha" "$T/repo/skills/beta" "$T/repo/.claude-plugin" "$T/repo/scripts"
  for n in alpha beta; do
    printf '%s\n' "1.0.0" > "$T/repo/skills/$n/VERSION"
    cat > "$T/repo/skills/$n/SKILL.md" <<EOF
---
name: $n
description: 假 skill 用于测试
metadata:
  version: 1.0.0
  display_name_zh: 甲名称-$n
  display_name_en: Alpha Name $n
---
# $n
EOF
  done
  cat > "$T/repo/.claude-plugin/marketplace.json" <<'EOF'
{
  "name": "fake",
  "owner": { "name": "tester" },
  "plugins": [
    { "name": "alpha", "displayName": "甲名称-alpha", "source": "./skills/alpha" },
    { "name": "beta",  "displayName": "甲名称-beta",  "source": "./skills/beta" }
  ]
}
EOF
  # pack-skill.sh 的检查会跑，给它一个能过的最小实现
  printf '#!/usr/bin/env bash\nexit 0\n' > "$T/repo/scripts/pack-skill.sh"
  chmod +x "$T/repo/scripts/pack-skill.sh"
}

echo "== 1. 正常态必须绿 =="
setup_repo
bash "$T/run.sh" "$T/repo" > "$T/ok.log" 2>&1; chk 0 $? "两处一致时 rc=0"
has "展示名同源" "$T/ok.log" "正常态打印展示名同源"

echo "== 2. 注入①：marketplace 的 displayName 与 SKILL.md 漂移 =="
setup_repo
python3 - "$T/repo/.claude-plugin/marketplace.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p, encoding="utf-8"))
for e in d["plugins"]:
    if e["name"] == "alpha":
        e["displayName"] = "改跑偏了"
json.dump(d, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
bash "$T/run.sh" "$T/repo" > "$T/b1.log" 2>&1; chk 1 $? "漂移时 rc=1"
has "两处漂移" "$T/b1.log" "点名是两处漂移"
has "以 SKILL.md 为准" "$T/b1.log" "给出以谁为准的口径"

echo "== 3. 注入②：SKILL.md 缺 display_name_zh =="
setup_repo
python3 - "$T/repo/skills/beta/SKILL.md" <<'PY'
import sys
p = sys.argv[1]
lines = [l for l in open(p, encoding="utf-8") if "display_name_zh" not in l]
open(p, "w", encoding="utf-8").writelines(lines)
PY
bash "$T/run.sh" "$T/repo" > "$T/b2.log" 2>&1; chk 1 $? "缺 zh 时 rc=1"
has "缺 display_name_zh" "$T/b2.log" "点名缺 display_name_zh"

echo "== 4. 注入③：SKILL.md 缺 display_name_en =="
setup_repo
python3 - "$T/repo/skills/alpha/SKILL.md" <<'PY'
import sys
p = sys.argv[1]
lines = [l for l in open(p, encoding="utf-8") if "display_name_en" not in l]
open(p, "w", encoding="utf-8").writelines(lines)
PY
bash "$T/run.sh" "$T/repo" > "$T/b3.log" 2>&1; chk 1 $? "缺 en 时 rc=1"
has "缺 display_name_en" "$T/b3.log" "点名缺 display_name_en"

echo "== 5. 注入④：marketplace 缺 displayName =="
setup_repo
python3 - "$T/repo/.claude-plugin/marketplace.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p, encoding="utf-8"))
for e in d["plugins"]:
    if e["name"] == "beta":
        e.pop("displayName", None)
json.dump(d, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
bash "$T/run.sh" "$T/repo" > "$T/b4.log" 2>&1; chk 1 $? "缺 displayName 时 rc=1"
has "缺 displayName" "$T/b4.log" "点名 marketplace 缺 displayName"

echo "== 6. 真仓库：7 个 skill 的展示名齐全且中英都有 =="
# 这一段直接跑真仓库，确保 7 个 skill 没漏写（假仓库只验逻辑，验不了内容）。
for d in "$SRC"/skills/*/; do
  n="$(basename "$d")"
  if grep -qE '^\s+display_name_zh:\s*\S' "$d/SKILL.md" 2>/dev/null; then
    echo "  ✓ $n 有 display_name_zh"; pass=$((pass+1))
  else
    echo "  ✗ $n 缺 display_name_zh"; fail=$((fail+1))
  fi
  if grep -qE '^\s+display_name_en:\s*\S' "$d/SKILL.md" 2>/dev/null; then
    echo "  ✓ $n 有 display_name_en"; pass=$((pass+1))
  else
    echo "  ✗ $n 缺 display_name_en"; fail=$((fail+1))
  fi
done

echo
echo "== 结果：$pass 通过 / $fail 失败 =="
[ "$fail" -eq 0 ] || exit 1
