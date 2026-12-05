#!/usr/bin/env bash
# install.sh 的回归测试：全程在临时 HOME / 临时项目目录里跑，不碰真实 ~/.workbuddy。
#
# 用法：./scripts/test-install.sh
#
# 覆盖的是「参数错误必须在动文件系统之前被拒」这条契约。踩过的两个坑：
#   ① `--project ""` 曾静默装到用户级目录（用户以为装进项目，实际污染全局），rc=0；
#   ② `$name（` 的全角括号被吞进变量名，set -u 下 unbound variable，
#      真正的错误信息打不出来且 rc 变成 1。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/home"
export HOME="$T/home"

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
no_global() {
  if [ -e "$HOME/.workbuddy/skills/eng-doc-system" ]; then
    echo "  ✗ $1（污染了用户级目录）"; fail=$((fail+1))
  else
    echo "  ✓ $1"; pass=$((pass+1))
  fi
}

echo "== 1. 显式空参数一律 rc=2，且不许动文件系统 =="
# 逐个写死调用，不用 for + eval：空参数在展开时容易被 shell 吞掉，测不到真实情况。
bash "$SRC/scripts/install.sh" --project "" >"$T/1.log" 2>&1; chk 2 $? "--project \"\""
has "非空路径" "$T/1.log" "错误信息定位到 --project"
bash "$SRC/scripts/install.sh" --project "   " >"$T/2.log" 2>&1; chk 2 $? "--project 纯空白"
has "不能全是空白" "$T/2.log" "错误信息说明是纯空白"
bash "$SRC/scripts/install.sh" "" >"$T/3.log" 2>&1; chk 2 $? "skill 名空串"
has "skill 名不能为空" "$T/3.log" "错误信息定位到 skill 名"
bash "$SRC/scripts/install.sh" "  " >"$T/4.log" 2>&1; chk 2 $? "skill 名纯空白"
bash "$SRC/scripts/install.sh" eng-doc-system --project "" >"$T/5.log" 2>&1; chk 2 $? "合法 skill + 空 project"
bash "$SRC/scripts/install.sh" a b >"$T/6.log" 2>&1; chk 2 $? "两个 skill 名"
has "只能指定一个" "$T/6.log" "错误信息说明重复指定"
bash "$SRC/scripts/install.sh" --bogus >"$T/7.log" 2>&1; chk 2 $? "未知参数"
no_global "所有错误场景都没有装到用户级目录"

echo "== 2. skill 不存在时错误要能打出来（全角括号 bug）=="
bash "$SRC/scripts/install.sh" notexist >"$T/8.log" 2>&1; chk 2 $? "rc=2（不是 unbound variable 的 1）"
has "skill 不存在: notexist" "$T/8.log" "错误文本正常输出"
has "可用:" "$T/8.log" "列出可用 skill"

echo "== 3. 正常安装仍然工作 =="
bash "$SRC/scripts/install.sh" eng-doc-system >"$T/9.log" 2>&1; chk 0 $? "装到用户级 rc=0"
has "installed: eng-doc-system@" "$T/9.log" "输出安装信息"
[ -f "$HOME/.workbuddy/skills/eng-doc-system/SKILL.md" ] \
  && { echo "  ✓ 目标文件落地"; pass=$((pass+1)); } \
  || { echo "  ✗ 目标文件缺失"; fail=$((fail+1)); }
[ -f "$HOME/.workbuddy/skills/eng-doc-system/.install.json" ] \
  && { echo "  ✓ 写入 .install.json"; pass=$((pass+1)); } \
  || { echo "  ✗ 缺 .install.json"; fail=$((fail+1)); }

echo "== 4. --project 装到指定项目，不碰全局 =="
bash "$SRC/scripts/install.sh" eng-doc-system --project "$T/proj" >"$T/10.log" 2>&1; chk 0 $? "项目安装 rc=0"
[ -f "$T/proj/.workbuddy/skills/eng-doc-system/SKILL.md" ] \
  && { echo "  ✓ 装到项目目录"; pass=$((pass+1)); } \
  || { echo "  ✗ 项目目录缺失"; fail=$((fail+1)); }

echo "== 5. --help 不写任何目录 =="
bash "$SRC/scripts/install.sh" --help >"$T/11.log" 2>&1; chk 0 $? "--help rc=0"
has "用法" "$T/11.log" "输出用法"

echo ""
echo "install 测试：$pass 通过，$fail 失败"
[ "$fail" = "0" ]
