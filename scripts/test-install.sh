#!/usr/bin/env bash
# install.sh 的回归测试：全程在临时 HOME / 临时项目目录里跑，不碰真实用户目录。
#
# 用法：./scripts/test-install.sh
#
# 覆盖的是「参数错误必须在动文件系统之前被拒」这条契约。踩过的两个坑：
#   ① `--project ""` 曾静默装到用户级目录（用户以为装进项目，实际污染全局），rc=0；
#   ② `$name（` 的全角括号被吞进变量名，set -u 下 unbound variable，
#      真正的错误信息打不出来且 rc 变成 1。
#
# 多宿主（--host）后新增一条纪律：**每个断言组用独立 HOME**。
# 曾经共用一个 HOME，"不该污染"的断言被前面故意安装的目录顶成恒假——测出来的红是假的，
# 改法不是调断言，而是让每组从干净 HOME 起跑。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
exists() { if [ -f "$1" ]; then echo "  ✓ $2"; pass=$((pass+1)); else echo "  ✗ $2（缺 $1）"; fail=$((fail+1)); fi; }
absent() { if [ -e "$1" ]; then echo "  ✗ $2（不该存在 $1）"; fail=$((fail+1)); else echo "  ✓ $2"; pass=$((pass+1)); fi; }

# 每个断言组从干净 HOME 起跑。参数：HOME 目录名（相对 $T）。
use_home() { export HOME="$T/$1"; mkdir -p "$HOME"; }

use_home home

echo "== 1. 显式空参数一律 rc=2，且不许动文件系统 =="
# 逐个写死调用，不用 for + eval：空参数在展开时容易被 shell 吞掉，测不到真实情况。
bash "$SRC/scripts/install.sh" --project "" >"$T/1.log" 2>&1; chk 2 $? "--project \"\""
has "非空路径" "$T/1.log" "错误信息定位到 --project"
bash "$SRC/scripts/install.sh" --project "   " >"$T/2.log" 2>&1; chk 2 $? "--project 纯空白"
has "不能全是空白" "$T/2.log" "错误信息说明是纯空白"
bash "$SRC/scripts/install.sh" "" >"$T/3.log" 2>&1; chk 2 $? "skill 名空串"
has "skill 名不能为空" "$T/3.log" "错误信息定位到 skill 名"
bash "$SRC/scripts/install.sh" "  " >"$T/4.log" 2>&1; chk 2 $? "skill 名纯空白"
bash "$SRC/scripts/install.sh" eng-workflow --project "" >"$T/5.log" 2>&1; chk 2 $? "合法 skill + 空 project"
bash "$SRC/scripts/install.sh" a b >"$T/6.log" 2>&1; chk 2 $? "两个 skill 名"
has "只能指定一个" "$T/6.log" "错误信息说明重复指定"
bash "$SRC/scripts/install.sh" --bogus >"$T/7.log" 2>&1; chk 2 $? "未知参数"
absent "$HOME/.workbuddy/skills" "所有错误场景都没有装到用户级目录"

echo "== 2. skill 不存在时错误要能打出来（全角括号 bug）=="
bash "$SRC/scripts/install.sh" notexist >"$T/8.log" 2>&1; chk 2 $? "rc=2（不是 unbound variable 的 1）"
has "skill 不存在: notexist" "$T/8.log" "错误文本正常输出"
has "可用:" "$T/8.log" "列出可用 skill"

echo "== 3. 正常安装仍然工作（默认宿主必须仍是 workbuddy）=="
bash "$SRC/scripts/install.sh" eng-workflow >"$T/9.log" 2>&1; chk 0 $? "装到用户级 rc=0"
has "installed: eng-workflow@" "$T/9.log" "输出安装信息"
exists "$HOME/.workbuddy/skills/eng-workflow/SKILL.md" "目标文件落地"
exists "$HOME/.workbuddy/skills/eng-workflow/.install.json" "写入 .install.json"
has '\[host=workbuddy\]' "$T/9.log" "未指定 --host 时默认 workbuddy"

echo "== 4. --project 装到指定项目，不碰全局 =="
use_home h4
bash "$SRC/scripts/install.sh" eng-workflow --project "$T/proj" >"$T/10.log" 2>&1; chk 0 $? "项目安装 rc=0"
exists "$T/proj/.workbuddy/skills/eng-workflow/SKILL.md" "装到项目目录"
absent "$HOME/.workbuddy/skills/eng-workflow" "项目安装不碰用户级"

echo "== 5. --help 不写任何目录 =="
use_home h5
bash "$SRC/scripts/install.sh" --help >"$T/11.log" 2>&1; chk 0 $? "--help rc=0"
has "用法" "$T/11.log" "输出用法"
has "--host" "$T/11.log" "用法里提到 --host"
bash "$SRC/scripts/install.sh" --list-hosts >"$T/11h.log" 2>&1; chk 0 $? "--list-hosts rc=0"
has ".claude/skills" "$T/11h.log" "列出宿主落点"
absent "$HOME/.workbuddy/skills" "--help / --list-hosts 不产生任何安装"

echo "== 6. --host 映射到各宿主目录 =="
use_home h6
for hp in claude:.claude codex:.agents cursor:.cursor gemini:.gemini copilot:.copilot windsurf:.codeium/windsurf; do
  h="${hp%%:*}"; p="${hp#*:}"
  bash "$SRC/scripts/install.sh" code-review --host "$h" >"$T/h-$h.log" 2>&1
  chk 0 $? "--host $h rc=0"
  exists "$HOME/$p/skills/code-review/SKILL.md" "$h 落到 ~/$p/skills"
done
absent "$HOME/.workbuddy/skills/code-review" "--host 指定宿主时不污染 .workbuddy"

echo "== 6a. trae 用户级按版本探测：无 ~/.trae-cn 时落国际版 ~/.trae =="
use_home h6a
bash "$SRC/scripts/install.sh" code-review --host trae >"$T/h-trae-intl.log" 2>&1; chk 0 $? "--host trae rc=0"
exists "$HOME/.trae/skills/code-review/SKILL.md" "国际版落 ~/.trae/skills"
absent "$HOME/.trae-cn/skills" "无 ~/.trae-cn 时不凭空创建国内版目录"

echo "== 6a2. trae 用户级按版本探测：有 ~/.trae-cn 时落国内版（核心回归）=="
# 这是 docs/8家实测清单.md 第四节记录的真问题：脚本原先写死 ~/.trae/skills，
# 在只装国内版的机器上 rc=0、输出 installed，但 IDE 读的是 ~/.trae-cn，永远看不到。
# 断言必须双向：落到 .trae-cn **并且**不再写无人读的 .trae。
use_home h6a2
mkdir -p "$HOME/.trae-cn"
bash "$SRC/scripts/install.sh" code-review --host trae >"$T/h-trae-cn.log" 2>&1; chk 0 $? "--host trae（CN 存在）rc=0"
exists "$HOME/.trae-cn/skills/code-review/SKILL.md" "国内版落 ~/.trae-cn/skills"
absent "$HOME/.trae/skills" "不得再写无人读的 ~/.trae/skills"
has '\[host=trae\]' "$T/h-trae-cn.log" ".install.json 仍记 host=trae"

echo "== 6a3. trae 项目级两家同路径，与版本无关 =="
use_home h6a3
mkdir -p "$HOME/.trae-cn"
bash "$SRC/scripts/install.sh" code-review --host trae --project "$T/proj-trae" >"$T/h-trae-proj.log" 2>&1
chk 0 $? "trae 项目级 rc=0"
exists "$T/proj-trae/.trae/skills/code-review/SKILL.md" "项目级落 <项目>/.trae/skills（CN 也一样）"
absent "$T/proj-trae/.trae-cn" "项目级不产生 .trae-cn"
absent "$HOME/.trae-cn/skills/code-review" "项目级安装不碰用户级"

echo "== 6b. codex 必须落 .agents/skills，不得再写 .codex/skills =="
# 依据：Codex 官方文档的发现路径只有 $CWD/.agents/skills、$CWD/../.agents/skills、
# $REPO_ROOT/.agents/skills、$HOME/.agents/skills、/etc/codex/skills。它**不读**
# `.codex/skills`。早先按目录名想当然映射到那里，装进去不生效且静默无报错。
# 这条是反向断言：防止以后有人凭"看起来对称"把 codex 改回 .codex。
use_home h6b
bash "$SRC/scripts/install.sh" code-review --host codex >"$T/h6b.log" 2>&1; chk 0 $? "--host codex rc=0"
exists "$HOME/.agents/skills/code-review/SKILL.md" "codex 落 ~/.agents/skills"
absent "$HOME/.codex/skills" "codex 不再创建 ~/.codex/skills"

echo "== 6c. --host agents 与 codex 同落点（共享路径）=="
use_home h6c
bash "$SRC/scripts/install.sh" code-review --host agents >"$T/h6c.log" 2>&1; chk 0 $? "--host agents rc=0"
exists "$HOME/.agents/skills/code-review/SKILL.md" "agents 落 ~/.agents/skills"
has '\[host=agents\]' "$T/h6c.log" ".install.json 记 host=agents（不是 codex）"

echo "== 7. 未知/空 --host 必须在动文件系统前拒绝 =="
use_home h7
bash "$SRC/scripts/install.sh" code-review --host vscode >"$T/h-bad.log" 2>&1; chk 2 $? "未知宿主 rc=2"
has "未知宿主" "$T/h-bad.log" "错误信息点明宿主名"
has "claude" "$T/h-bad.log" "错误信息列出可用宿主"
bash "$SRC/scripts/install.sh" code-review --host "" >"$T/h-empty.log" 2>&1; chk 2 $? "空宿主 rc=2"
bash "$SRC/scripts/install.sh" code-review --host >"$T/h-miss.log" 2>&1; chk 2 $? "缺宿主参数 rc=2"
absent "$HOME/.workbuddy/skills" "非法 --host 没有装到任何目录"

echo "== 8. 项目级 --host 落到项目内，不碰用户级 =="
use_home h8
bash "$SRC/scripts/install.sh" code-review --host claude --project "$T/proj2" >"$T/h-proj.log" 2>&1
chk 0 $? "项目级 --host claude rc=0"
exists "$T/proj2/.claude/skills/code-review/SKILL.md" "项目内 .claude/skills"
absent "$HOME/.claude/skills/code-review" "项目级安装不碰用户级 .claude"

echo "== 9. --host all 一次装全部宿主 =="
use_home h9
bash "$SRC/scripts/install.sh" release-ops --host all --project "$T/proj3" >"$T/h-all.log" 2>&1
chk 0 $? "--host all rc=0"
# codex 与 agents 项目级是同一目录（.agents/skills），故这里只出现一次
for p in .workbuddy .claude .agents .cursor .gemini .github .windsurf .trae; do
  exists "$T/proj3/$p/skills/release-ops/SKILL.md" "all 覆盖 $p"
done
absent "$T/proj3/.codex/skills" "all 不产生 .codex/skills（Codex 不读该路径）"
has '\[host=' "$T/h-all.log" "输出标明宿主"

echo "== 10. .install.json 记录宿主，且不把 __pycache__ 装进副本 =="
use_home h10
bash "$SRC/scripts/install.sh" eng-workflow --host claude >"$T/h10.log" 2>&1; chk 0 $? "装 eng-workflow 到 claude"
if python3 - "$HOME/.claude/skills/eng-workflow/.install.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
assert d.get("host") == "claude", d.get("host")
assert d.get("skill") == "eng-workflow"
assert d.get("version"), "version 缺失"
PY
then echo "  ✓ .install.json 记录 host / skill / version"; pass=$((pass+1))
else echo "  ✗ .install.json 字段不全"; fail=$((fail+1)); fi
absent "$HOME/.claude/skills/eng-workflow/scripts/__pycache__" "未把 __pycache__ 装进副本"
# CHANGELOG.md 是仓库真源，不进安装副本（eng-workflow 一份 92KB，常驻上下文）。
# 两条安装路径（rsync / cp 退化）都必须排除；这里测 rsync 路径。
absent "$HOME/.claude/skills/eng-workflow/CHANGELOG.md" "未把 CHANGELOG.md 装进副本"
# 旧副本升级：上游已装过带 CHANGELOG.md 的版本，重装必须把它清掉。
# 踩过的坑：rsync --exclude 会同时保护接收端同名文件不被 --delete 删除，
# 首装断言（目标原本没有该文件）抓不到，只有"先放一份再装"才验得出来。
touch "$HOME/.claude/skills/eng-workflow/CHANGELOG.md"
bash "$SRC/scripts/install.sh" eng-workflow --host claude >>"$T/h10.log" 2>&1; chk 0 $? "重装 rc=0"
absent "$HOME/.claude/skills/eng-workflow/CHANGELOG.md" "重装清掉旧副本里的 CHANGELOG.md"

echo "== 无 .git 的目录里必须 rc=0（首次安装场景）=="
# 踩过的真 bug：install_one 末尾写成 `[ -n "$commit" ] && echo ...`，
# commit 为空时整条列表返回 1，成了函数返回值 → install.sh rc=1。
# 而 commit 为空恰好只发生在「源目录不是 git 仓库」时，也就是 install-remote.sh
# 解压出来的快照目录——**首装 100% 命中**，但本机在仓库内怎么测都是绿的。
# 所以这一组必须用「拷贝出来的非 git 目录」当源，不能用 $SRC。
# 做法：把 skills 与 scripts 拷到临时目录（不带 .git），在那里跑 install.sh。
NOGIT="$T/nogit-repo"
mkdir -p "$NOGIT"
cp -R "$SRC/skills" "$SRC/scripts" "$NOGIT/" 2>/dev/null
if [ -d "$NOGIT/.git" ]; then
  echo "  ✗ 测试装置出错：拷贝出来的目录带 .git，测不到目标场景"; fail=$((fail+1))
else
  use_home home_nogit
  bash "$NOGIT/scripts/install.sh" eng-workflow --host claude >"$T/nogit.log" 2>&1
  chk 0 $? "非 git 源目录下 install.sh rc=0"
  if [ -f "$HOME/.claude/skills/eng-workflow/SKILL.md" ]; then
    echo "  ✓ 非 git 源目录下文件确实装好了（rc=0 不是靠静默跳过换来的）"; pass=$((pass+1))
  else
    echo "  ✗ 非 git 源目录下没装出 SKILL.md"; fail=$((fail+1))
  fi
  # 顺带确认：非 git 时不该打印「来源:」那行（没有 commit 可报）
  if grep -q '来源:' "$T/nogit.log"; then
    echo "  ✗ 无 commit 时仍打印了「来源:」行"; fail=$((fail+1))
  else
    echo "  ✓ 无 commit 时不打印「来源:」行"; pass=$((pass+1))
  fi
fi

echo ""
echo "install 测试：$pass 通过，$fail 失败"
[ "$fail" = "0" ]