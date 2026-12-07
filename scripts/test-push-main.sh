#!/usr/bin/env bash
# push-main.sh 的回归测试：全程本地 bare 仓库，不访问网络、不碰真实远程。
#
# 用法：./scripts/test-push-main.sh
#
# 覆盖 push-main.sh 的三条契约：
#   ① 幂等——已同步再跑必须 0 退出，不产生无意义推送；
#   ② 绝不 force push——远端领先或分叉时拒绝，且远端引用不动；
#   ③ dry-run 不改远端 + 参数空值退货用码 2。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
cleanup() { rm -rf "$T"; }
trap cleanup EXIT

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（未找到：$1）"; fail=$((fail+1)); fi; }
remote_head() { git --git-dir="$T/remote.git" rev-parse refs/heads/main 2>/dev/null || true; }

git init -q --bare "$T/remote.git"
git --git-dir="$T/remote.git" symbolic-ref HEAD refs/heads/main
# 这里故意 clone 一个**空** bare 仓库：首推场景的定义就是「远端还没有 main」。
# git 会因此打印 "warning: You appear to have cloned an empty repository."，
# 那是预期行为而非问题——但混在测试输出里会被误读成失败信号。
# 只过滤这一句特定提示，不过滤 stderr：真失败（如路径不存在 rc=128）的错误信息
# 必须原样保留，否则排查时只能看到一句「静默失败」。
_clone_out="$(git clone -q "$T/remote.git" "$T/w" 2>&1)" || {
  printf '%s\n' "$_clone_out" | grep -v "cloned an empty repository" >&2
  exit 1
}
printf '%s\n' "$_clone_out" | grep -v "cloned an empty repository" >&2 || true
cd "$T/w"
mkdir -p scripts && cp "$SRC/scripts/push-main.sh" scripts/
printf 'init\n' > README.md
git add -A && git commit -qm init

echo "== 首次推送 =="
out="$(./scripts/push-main.sh 2>&1)"; rc=$?
chk 0 "$rc" "远端无分支时推送成功"
LOCAL="$(git rev-parse HEAD)"
chk "$LOCAL" "$(remote_head)" "首次推送后远端指向本地 HEAD"
printf '%s\n' "$out" > "$T/o-first"
has "首次推送" "$T/o-first" "报告说明是首次推送"

echo "== 幂等：已同步再跑 =="
out="$(./scripts/push-main.sh 2>&1)"; rc=$?
chk 0 "$rc" "已同步时 0 退出"
printf '%s\n' "$out" > "$T/o-sync"
has "无需推送" "$T/o-sync" "明确报告无需推送"

echo "== 本地领先：快进推送 =="
printf 'more\n' >> README.md && git commit -qam more
./scripts/push-main.sh >/dev/null 2>&1; rc=$?
chk 0 "$rc" "本地领先时推送成功"
chk "$(git rev-parse HEAD)" "$(remote_head)" "快进后远端指向本地 HEAD"

echo "== dry-run 不改远端 =="
printf 'dry\n' >> README.md && git commit -qam dry
BEFORE="$(remote_head)"
./scripts/push-main.sh --dry-run >/dev/null 2>&1; rc=$?
chk 0 "$rc" "dry-run 0 退出"
chk "$BEFORE" "$(remote_head)" "dry-run 不改动远端"

echo "== 远端提交不在本地：拒绝并提示 fetch =="
git clone -q "$T/remote.git" "$T/w2"
cd "$T/w2"
printf 'remote\n' > remote.txt
git add -A && git commit -qm remote
git push -q origin main
AHEAD="$(remote_head)"
cd "$T/w"
out="$(./scripts/push-main.sh 2>&1)"; rc=$?
chk 1 "$rc" "远端有新提交且本地无该对象时拒绝"
printf '%s\n' "$out" > "$T/o-fetch"
has "git fetch" "$T/o-fetch" "提示先 fetch"
chk "$AHEAD" "$(remote_head)" "拒绝时远端引用未被改动"

echo "== 分叉：fetch 后仍拒绝，绝不 force push =="
git fetch -q origin main
OUT_BEFORE="$(remote_head)"
out="$(./scripts/push-main.sh 2>&1)"; rc=$?
chk 1 "$rc" "分叉时 1 退出"
printf '%s\n' "$out" > "$T/o-diverged"
has "force push" "$T/o-diverged" "错误信息点明绝不 force push"
chk "$OUT_BEFORE" "$(remote_head)" "分叉拒绝后远端引用未被覆盖"

echo "== 参数防护 =="
./scripts/push-main.sh --remote >/dev/null 2>&1; chk 2 "$?" "--remote 缺值退出 2"
./scripts/push-main.sh --branch >/dev/null 2>&1; chk 2 "$?" "--branch 缺值退出 2"
./scripts/push-main.sh --bogus >/dev/null 2>&1; chk 2 "$?" "未知参数退出 2"
./scripts/push-main.sh --branch no-such-branch >/dev/null 2>&1; chk 1 "$?" "不存在的分支退出 1"

echo ""
echo "push-main 回归：$pass 通过，$fail 失败"
[ "$fail" -eq 0 ] || exit 1
