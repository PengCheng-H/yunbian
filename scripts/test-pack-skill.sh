#!/usr/bin/env bash
# pack-skill.sh 的回归测试：全程输出到临时目录，不碰仓库。
#
# 用法：./scripts/test-pack-skill.sh
#
# 覆盖四条最容易被改坏、且坏了不容易发现的契约：
#   ① **参数防护**：非法输入必须在动文件之前拒绝，不能先建目录再报错。
#   ② **zip 顶层形态**：必须是 `<skill>/` 而不是散文件。散文件会让市场解压出
#      一堆垃圾文件铺在用户目录里——这是打包工具最常见的错误，而且**解压前
#      看不出来**，等用户发现时已经脏了。
#   ③ **必需文件**：README（市场卡片正文）、LICENSE（随包授权凭证）、
#      SKILL.md（入口）、VERSION（版本自检）四件必须都在包里。
#      仓库根有 LICENSE 不等于分发包里有——zip 只打 skill 目录。
#   ④ **体检拦截**：缺任何一件必须 rc=1 且点名，不能静默打出一个残缺包。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2" 2>/dev/null; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
ziphas() { if printf '%s' "$1" | grep -qx -- "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（包里没有 $2）"; fail=$((fail+1)); fi; }

echo "== 1. 参数防护（动文件之前拒绝）=="
bash "$SRC/scripts/pack-skill.sh" >"$T/1.log" 2>&1; chk 2 $? "缺 skill 名 rc=2"
has "用法" "$T/1.log" "缺参数时打印用法"
bash "$SRC/scripts/pack-skill.sh" notexist >"$T/2.log" 2>&1; chk 2 $? "skill 不存在 rc=2（源错误）"
has "可用:" "$T/2.log" "名字打错时列出可用 skill"
bash "$SRC/scripts/pack-skill.sh" code-review --out "" >"$T/3.log" 2>&1; chk 2 $? "空 out rc=2"
bash "$SRC/scripts/pack-skill.sh" --help >"$T/4.log" 2>&1; chk 0 $? "--help rc=0"
has "退出码" "$T/4.log" "帮助说明退出码语义"
# 帮助里绝不能出现脚本源码。实测踩过：usage() 写死 `sed -n '2,30p'` 而注释块
# 只到第 27 行，于是 `set -uo pipefail`、`REPO_ROOT=...` 被打进帮助里，
# 用户看帮助看见半截脚本——只断言「有帮助文字」抓不到，必须反向断言。
if grep -qE '^set -|^REPO_ROOT=|^SKILLS_DIR=|^while |^usage\(\)' "$T/4.log"; then
  echo "  ✗ 帮助里混入了脚本源码（usage 的注释范围写错了）"; fail=$((fail+1))
else
  echo "  ✓ 帮助只含注释，不含源码"; pass=$((pass+1))
fi

echo "== 2. 真打一个包：顶层形态与必需文件 =="
mkdir -p "$T/out"
bash "$SRC/scripts/pack-skill.sh" code-review --out "$T/out" >"$T/5.log" 2>&1
chk 0 $? "打包 rc=0"
ZIP="$(ls "$T/out"/*.zip 2>/dev/null | head -1 || true)"
if [ -z "$ZIP" ]; then
  echo "  ✗ 没有生成 zip"; fail=$((fail+1))
else
  echo "  ✓ 生成了 $(basename "$ZIP")"; pass=$((pass+1))
  LIST="$(unzip -Z1 "$ZIP" 2>/dev/null || true)"
  # 顶层必须是 code-review/ 前缀。散文件形态的第一条会是 SKILL.md 而非 code-review/SKILL.md。
  ziphas "$LIST" "code-review/SKILL.md" "包内有 code-review/SKILL.md（顶层为 <skill>/，不是散文件）"
  ziphas "$LIST" "code-review/README.md" "包内有 README.md（市场卡片正文）"
  ziphas "$LIST" "code-review/LICENSE" "包内有 LICENSE（随包授权凭证）"
  ziphas "$LIST" "code-review/VERSION" "包内有 VERSION"
  # references/ 必须一起进包，否则方法论缺章
  if printf '%s' "$LIST" | grep -q '^code-review/references/'; then
    echo "  ✓ 包内带 references/"; pass=$((pass+1))
  else
    echo "  ✗ 包内缺 references/"; fail=$((fail+1))
  fi
  # CHANGELOG.md 是仓库真源，不进分发包（eng-workflow 一份 92KB，≈28k token）。
  # 反向断言：包内一旦混进 CHANGELOG.md，说明 pack-skill.sh 的 -x 排除漏了。
  if printf '%s' "$LIST" | grep -q 'CHANGELOG\.md'; then
    echo "  ✗ 包里混入 CHANGELOG.md（仓库真源不进分发包）"; fail=$((fail+1))
  else
    echo "  ✓ 包内不含 CHANGELOG.md"; pass=$((pass+1))
  fi
  # 派生物不该进包：.DS_Store / __pycache__ / *.pyc
  if printf '%s' "$LIST" | grep -qE '\.DS_Store|__pycache__|\.pyc$'; then
    echo "  ✗ 包里混入派生物（.DS_Store/__pycache__/*.pyc）"; fail=$((fail+1))
  else
    echo "  ✓ 包内无派生物"; pass=$((pass+1))
  fi
fi

echo "== 3. --dry-run 不产出文件 =="
bash "$SRC/scripts/pack-skill.sh" code-review --out "$T/dry" --dry-run >"$T/6.log" 2>&1
chk 0 $? "dry-run rc=0"
if [ -d "$T/dry" ] && [ -n "$(ls -A "$T/dry" 2>/dev/null || true)" ]; then
  echo "  ✗ dry-run 却产出了文件"; fail=$((fail+1))
else
  echo "  ✓ dry-run 不产出文件"; pass=$((pass+1))
fi

echo "== 4. 体检拦截：缺必需文件必须 rc=1 且点名 =="
# 复制一份最小仓库形状，删掉 README 后打——必须被拦，不能打出残缺包。
# 这是本节的核心：**门禁自己的失效方式是全绿**，所以必须验"该红的时候真的红"。
FAKE="$T/fake"
mkdir -p "$FAKE/skills/demo/references" "$FAKE/scripts"
printf '1.0.0\n' > "$FAKE/skills/demo/VERSION"
printf -- '---\nname: demo\nmetadata:\n  version: 1.0.0\n---\n# demo\n' > "$FAKE/skills/demo/SKILL.md"
printf '# c\n' > "$FAKE/skills/demo/CHANGELOG.md"
printf '# License\n' > "$FAKE/skills/demo/LICENSE"
printf 'x\n' > "$FAKE/skills/demo/references/r.md"
# 故意不写 README.md
cp "$SRC/scripts/pack-skill.sh" "$FAKE/scripts/pack-skill.sh"
bash "$FAKE/scripts/pack-skill.sh" demo --out "$T/bad" >"$T/7.log" 2>&1
chk 1 $? "缺 README 时 rc=1（不打残缺包）"
has "README" "$T/7.log" "错误信息点名 README"
if ls "$T/bad"/*.zip >/dev/null 2>&1; then
  echo "  ✗ 体检没过却仍生成了 zip"; fail=$((fail+1))
else
  echo "  ✓ 体检没过不生成 zip"; pass=$((pass+1))
fi

echo "== 5. 版本号交叉校验：VERSION 与 frontmatter 不一致必须拦 =="
printf '# 卡片正文\n' > "$FAKE/skills/demo/README.md"
printf '2.0.0\n' > "$FAKE/skills/demo/VERSION"    # VERSION 说 2.0.0，frontmatter 还是 1.0.0
bash "$FAKE/scripts/pack-skill.sh" demo --out "$T/bad2" >"$T/8.log" 2>&1
chk 1 $? "版本号不一致 rc=1"
has "version" "$T/8.log" "错误信息点出版本号问题"

echo "== 6. all 打包：每个 skill 都要出一个 zip =="
mkdir -p "$T/all"
bash "$SRC/scripts/pack-skill.sh" all --out "$T/all" >"$T/9.log" 2>&1
chk 0 $? "all 打包 rc=0"
EXPECT="$(find "$SRC/skills" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')"
GOT="$(find "$T/all" -maxdepth 1 -name '*.zip' | wc -l | tr -d ' ')"
chk "$EXPECT" "$GOT" "all 打出的 zip 数与 skills/ 目录数一致（${EXPECT} 个）"

echo ""
if [ "$fail" -eq 0 ]; then
  echo "pack-skill 测试：$pass 通过，0 失败"
  exit 0
else
  echo "pack-skill 测试：$pass 通过，$fail 失败"
  exit 1
fi