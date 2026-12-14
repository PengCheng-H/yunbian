#!/usr/bin/env bash
# install-remote.sh 的回归测试。
#
# 用法：./scripts/test-install-remote.sh
#
# 与其他 test-*.sh 的分工：
#   test-install.sh        → install.sh 的参数契约（仓库内安装）
#   test-install-remote.sh → 本脚本的**取包 + 解压 + 落点复核**链路（仓库外安装）
#
# **全程不依赖网络。** 用 `--repo localhost/x` 这种必然 404 的仓库测参数与依赖路径，
# 用临时造的 zip 测解压链路。理由：CI 跑在 GitHub runner 上可以联网，但本脚本的主
# 价值恰恰是「弱网/断网时行为可控」——测试也必须是可控的，不能靠网络赌。
#
# 踩过的三个坑，每个都有对应断言：
#   ① Info-ZIP 6.00 解 GitHub archive zip 时，38 个带 UTF-8 标志位的条目会被二次
#      解释 → "write error (disk full?)" + 交互式追问 → 管道场景 rc=50 且 skills/
#      根本没解出来。断言：必须用 python3 解压，源码里不许出现 `unzip `。
#   ② `unzip -d <dir>` 在 dir 不存在时 rc=2 直接失败。断言：解压前必须 makedirs。
#   ③ 版本号源曾写成 `skills/.repo-version`（从不存在）+ grep README（拿到举例中的
#      repo-v1.1.4 陈旧假版本）。断言：只认 CHANGELOG 段标题，且取不到时**打印
#      "未能读取"而不是猜**。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SUT="$SRC/scripts/install-remote.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

pass=0
fail=0
chk()   { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has()   { if grep -q -- "$1" "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
hasnt() { if grep -q -- "$1" "$2"; then echo "  ✗ $3（不该出现 $1）"; fail=$((fail+1)); else echo "  ✓ $3"; pass=$((pass+1)); fi; }

if [ ! -f "$SUT" ]; then
  echo "  ✗ 找不到被测脚本 $SUT"
  exit 1
fi

echo "== 1. 语法与可执行位 =="
bash -n "$SUT" 2>"$T/syn.log"
chk 0 $? "bash -n 通过"
if [ -x "$SUT" ]; then echo "  ✓ 有可执行位（curl | bash 不需要，但仓库内直接跑需要）"; pass=$((pass+1));
else echo "  ✗ 缺可执行位：chmod +x scripts/install-remote.sh"; fail=$((fail+1)); fi

echo "== 2. 参数错误一律 rc=2，且在联网之前拒绝 =="
# 每条都限定 5 秒：若因「没提前校验」而走到网络，会超时而不是秒回，测得到区别。
#
# ⚠ 不能直接用 `timeout`：**macOS 没有 GNU timeout**（只有装了 coreutils 才有
#   gtimeout）。CI 的 macos-latest 上 `timeout` 返回 127 command not found，
#   于是这一组 9 条断言全报「期望 2，实际 127」——而本地 macOS 因为 brew 装了
#   coreutils 反而绿。**这正是「本地绿、CI 红」最典型的成因：测试依赖了本机软环境。**
#   改为自建保护：有 timeout/gtimeout 就用，都没有就用 shell 自带的后台+kill 兜住。
if command -v timeout >/dev/null 2>&1; then _TO="timeout 5"
elif command -v gtimeout >/dev/null 2>&1; then _TO="gtimeout 5"
else _TO=""; fi

run_args() {
  if [ -n "$_TO" ]; then
    ( cd "$T" && $_TO bash "$SUT" "$@" )
  else
    # 没有 timeout 可用时的兜底：后台跑 + 3 秒后 kill。
    # 之所以给 3 秒而不是 5 秒：参数错误本应立即返回，需要 kill 就说明校验跑到了网络，
    # 这里只是为了让测试别挂死，不是在测性能。
    ( cd "$T" && bash "$SUT" "$@" ) &
    local pid=$!
    ( sleep 3; kill -9 "$pid" 2>/dev/null ) &
    local killer=$!
    wait "$pid"; local rc=$?
    kill "$killer" 2>/dev/null
    wait "$killer" 2>/dev/null
    return $rc
  fi
}
run_args --host >"$T/a1.log" 2>&1; chk 2 $? "--host 缺参数"
has "需要参数" "$T/a1.log" "错误信息说明缺参数"
run_args --skill >"$T/a2.log" 2>&1; chk 2 $? "--skill 缺参数"
run_args --host nosuchhost >"$T/a3.log" 2>&1; chk 2 $? "未知宿主"
has "未知宿主" "$T/a3.log" "错误信息点名未知宿主"
run_args --bogus >"$T/a4.log" 2>&1; chk 2 $? "未知参数"
run_args --ref 'a b;rm -rf /' >"$T/a5.log" 2>&1; chk 2 $? "--ref 含可疑字符被拒"
has "可疑字符" "$T/a5.log" "错误信息说明字符可疑"
run_args --skill '   ' --ref main >"$T/a6.log" 2>&1; chk 2 $? "skill 名纯空白"

echo "== 3. 帮判断分支还是 tag：先分支后 tag，靠 HTTP 事实不靠猜 =="
has 'refs/heads/' "$SUT" "源码先试 refs/heads/"
has 'refs/tags/' "$SUT" "失败后回退 refs/tags/"
# 顺序必须有向上依赖：heads 出现在 tags 之前，否则「先 tag 后分支」也满足上面两条
_heads_line="$(grep -n 'refs/heads/' "$SUT" | head -1 | cut -d: -f1)"
_tags_line="$(grep -n 'refs/tags/' "$SUT" | head -1 | cut -d: -f1)"
if [ -n "$_heads_line" ] && [ -n "$_tags_line" ] && [ "$_heads_line" -lt "$_tags_line" ]; then
  echo "  ✓ 分支优先于 tag（行 ${_heads_line} < ${_tags_line}）"; pass=$((pass+1))
else
  echo "  ✗ 顺序不对：heads 在 ${_heads_line} 行、tags 在 ${_tags_line} 行"; fail=$((fail+1))
fi

echo "== 4. 解压必须走 python3 zipfile，不许调 unzip =="
# 坑①：Info-ZIP 6.00 对 GitHub archive 的 UTF-8 标志条目会解坏并交互式追问。
# 只匹配「命令行位置的 unzip」：注释里提到 unzip 是说明，不是调用。
if grep -qE '^[^#]*unzip[[:space:]]' "$SUT"; then
  echo "  ✗ 源码里有 unzip 调用（应全改 python3 zipfile）"; fail=$((fail+1))
else
  echo "  ✓ 没有 unzip 调用（注释里的说明不算）"; pass=$((pass+1))
fi
has 'zipfile' "$SUT" "源码里确实用 zipfile"
has 'extractall' "$SUT" "调用 extractall"
has 'testzip' "$SUT" "解压前做 CRC 校验（识别下载截断）"
# 坑②：解压前目录必须存在（python 侧 makedirs）
has 'makedirs' "$SUT" "解压目标目录自动创建（对应 unzip -d 不会建目录的坑）"
# 依赖声明里不许再要求 unzip
hasnt '缺少依赖 unzip' "$SUT" "unzip 不在硬依赖里（它不是解压执行者）"
has 'for c in curl' "$SUT" "curl 与 python3 同列硬依赖"
# python3 是解压执行者，缺了就没法装，必须是硬依赖
if grep -qE 'for c in curl python3' "$SUT"; then
  echo "  ✓ python3 列入硬依赖"; pass=$((pass+1))
else
  echo "  ✗ python3 不是硬依赖——但解压完全靠它，缺了会在中途炸"; fail=$((fail+1))
fi

echo "== 5. 版本号来源只认 CHANGELOG 段标题 =="
has 'CHANGELOG.md' "$SUT" "版本取自 CHANGELOG"
# 只认真正的取用（curl 到该路径），注释里提「曾经用过」是记录不是回退
if grep -qE 'curl[^\n]*skills/\.repo-version' "$SUT"; then
  echo "  ✗ 仍在从 skills/.repo-version 取版本（该文件从不存在）"; fail=$((fail+1))
else
  echo "  ✓ 不再从 skills/.repo-version 取版本"; pass=$((pass+1))
fi
has 'repo-v\[0-9\]' "$SUT" "用段标题形态正则，不全文 grep"
has '未能读取' "$SUT" "取不到版本时明确说「未能读取」而不是猜"
# 降级不能拦主流程：版本号那段必须在 if/else 里，不能 die
if grep -q 'curl.*CHANGELOG.*&&' "$SUT" || grep -q 'if curl.*CHANGELOG' "$SUT"; then
  echo "  ✓ 版本号请求包在条件里（失败不致命）"; pass=$((pass+1))
else
  echo "  ✗ 版本号请求没有容错，失败会中断安装"; fail=$((fail+1))
fi
if grep -qF -- '--max-time 12' "$SUT"; then
  echo "  ✓ 版本号请求有超时（弱网下不许挂住首屏）"; pass=$((pass+1))
else
  echo "  ✗ 版本号请求无超时，弱网下会挂住首屏"; fail=$((fail+1))
fi

echo "== 6. 网络阶段必须有超时，且不许无限挂起 =="
# 数 curl 调用里有几个带 --max-time，必须与 curl 调用数对齐
# 只数「真正发请求」的行：注释里的示例不进计数
_curl_calls="$(grep -E '^[^#]*curl -fsSL' "$SUT" | wc -l | tr -d ' ')"
_curl_timeouts="$(grep -E '^[^#]*curl -fsSL.*--max-time' "$SUT" | wc -l | tr -d ' ')"
if [ "$_curl_calls" -gt 0 ] && [ "$_curl_calls" = "$_curl_timeouts" ]; then
  echo "  ✓ $_curl_calls 处 curl 全部带超时"; pass=$((pass+1))
else
  echo "  ✗ curl 调用 $_curl_calls 处，带超时的只有 $_curl_timeouts 处"; fail=$((fail+1))
fi

echo "== 7. 管道安全：不读 stdin =="
# 坑：curl | bash 时 stdin 是脚本本身，任何 read 会吃掉后续脚本
hasnt ' read -' "$SUT" "没有 read - 吞 stdin"
# 子命令（bash install.sh / curl）都该显式 < /dev/null
_explicit="$(grep -c '</dev/null' "$SUT" || true)"
if [ "$_explicit" -ge 4 ]; then
  echo "  ✓ $_explicit 处显式 </dev/null（子命令不抢 stdin）"; pass=$((pass+1))
else
  echo "  ✗ 只有 $_explicit 处 </dev/null，管道场景下子命令可能吃掉脚本"; fail=$((fail+1))
fi
# 收尾不用 set -e：要区分 1/2/3 三种退出码
hasnt 'set -euo pipefail' "$SUT" "顶层没有 set -e（保留自己的退出码语义）"
has 'set -uo pipefail' "$SUT" "开着 -u 与 pipefail"

echo "== 8. 复核：装完要能读回来 =="
has '复核' "$SUT" "有复核段"
has 'SKILL.md' "$SUT" "复核数 SKILL.md 存在性"
has '.trae-cn' "$SUT" "trae 落点按版本探测（本仓库踩过的真坑）"
has '.agents/skills' "$SUT" "codex 走 .agents/skills"

echo "== 9. 调用仓库内的 install.sh 而不是重写一份路径表 =="
has 'scripts/install.sh' "$SUT" "复用 install.sh"
has 'list-hosts' "$SUT" "dry-run 借 install.sh 的 --list-hosts 输出落点"

echo "== 10. 真实解压链路（本地造 zip，不联网）=="
# 造一个带中文名 + 深目录的 zip，用脚本里同一段 python 解压并核对
mkdir -p "$T/fake/repo-main/docs" "$T/fake/repo-main/skills/demo/scripts"
printf 'x\n' > "$T/fake/repo-main/docs/8家实测清单.md"
printf '# demo\n' > "$T/fake/repo-main/skills/demo/SKILL.md"
printf '#!/bin/sh\n' > "$T/fake/repo-main/skills/demo/scripts/install.sh"
( cd "$T/fake" && python3 -c "
import zipfile, os
with zipfile.ZipFile('$T/fake.zip','w') as z:
    for root,_,files in os.walk('repo-main'):
        for f in files:
            z.write(os.path.join(root,f))
" )
mkdir -p "$T/out"
python3 - "$T/fake.zip" "$T/out" <<'PY'
import os, sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
with zipfile.ZipFile(src) as z:
    assert z.testzip() is None
    z.extractall(dst)
PY
chk 0 $? "python3 解压本地 zip 成功"
if [ -f "$T/out/repo-main/docs/8家实测清单.md" ]; then
  echo "  ✓ 中文文件名正确还原（unzip 6.00 在这里会解坏）"; pass=$((pass+1))
else
  echo "  ✗ 中文文件名没解出来"; fail=$((fail+1))
fi
if [ -f "$T/out/repo-main/skills/demo/SKILL.md" ]; then
  echo "  ✓ 深目录结构保持"; pass=$((pass+1))
else
  echo "  ✗ 深目录丢了"; fail=$((fail+1))
fi
# 目标目录不存在的情况（坑②）：makedirs 生效则目录被建出来
rm -rf "$T/out2"
python3 - "$T/fake.zip" "$T/out2/deep/nested" <<'PY' 2>/dev/null
import os, sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
with zipfile.ZipFile(src) as z:
    z.extractall(dst)
PY
if [ -d "$T/out2/deep/nested" ]; then
  echo "  ✓ 目标目录不存在时自动创建（unzip -d 此处会 rc=2）"; pass=$((pass+1))
else
  echo "  ✗ 目标目录不存在时失败"; fail=$((fail+1))
fi

echo ""
echo "== 汇总 =="
echo "  通过 ${pass}，失败 ${fail}"
[ "$fail" -eq 0 ] || exit 1
