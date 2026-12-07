#!/usr/bin/env bash
# task-worktree.sh 的端到端自测：临时 bare 仓库，不碰真实项目。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/task-worktree.sh"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/parallel-work-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

PASS=0
ok()   { printf 'ok %d - %s\n' "$PASS" "$1"; PASS=$((PASS+1)); }
fail() { echo "FAIL: $*" >&2; exit 1; }

git init -q --bare "$TMP/remote.git"
git -C "$TMP/remote.git" symbolic-ref HEAD refs/heads/main
git clone -q "$TMP/remote.git" "$TMP/main"
git -C "$TMP/main" config user.email test@example.com
git -C "$TMP/main" config user.name Test
printf '# demo\n' > "$TMP/main/README.md"
git -C "$TMP/main" add README.md
git -C "$TMP/main" commit -qm init
git -C "$TMP/main" push -q -u origin main
cd "$TMP/main"

"$SCRIPT" new alpha --topic "任务 A" >/dev/null
WT="$TMP/main-task-alpha"
MAN="$TMP/main/.git/parallel-work/alpha.env"
[ -d "$WT" ] || fail "worktree 未创建"
git show-ref --verify --quiet refs/heads/task/alpha || fail "分支未创建"
[ -f "$MAN" ] || fail "台账未写入"
ok "new 创建分支、worktree 与台账"

"$SCRIPT" new alpha --topic "任务 A" > "$TMP/out"
grep -q '已存在' "$TMP/out" || fail "重复 new 未幂等返回"
ok "new 幂等"

"$SCRIPT" list | grep -q $'alpha\ttask/alpha' || fail "list 未列出任务"
ok "list 可发现任务"

"$SCRIPT" status alpha | grep -q 'task: alpha' || fail "status 输出异常"
ok "status 可读台账"

printf 'change\n' > "$WT/a.txt"
git -C "$WT" add a.txt
git -C "$WT" commit -qm 'alpha work'
printf 'dirty\n' > "$WT/dirty.txt"
if "$SCRIPT" close alpha >/dev/null 2>&1; then fail "脏工作区应拒绝关闭"; fi
ok "脏 worktree 拒绝 close"

rm -f "$WT/dirty.txt"
"$SCRIPT" status alpha | grep -qE '基线独有 / 本分支独有: [0-9]+[[:space:]]+1' \
  || fail "ahead/behind 统计异常"
ok "status 显示 ahead/behind"

"$SCRIPT" close alpha >/dev/null
[ ! -d "$WT" ] || fail "worktree 未移除"
grep -q '^status=closed$' "$MAN" || fail "台账未标记 closed"
git show-ref --verify --quiet refs/heads/task/alpha || fail "未合并分支应保留"
ok "close 移除干净 worktree、保留未合并分支"

"$SCRIPT" new beta --dir "$TMP/custom-beta" --prefix fix >/dev/null
[ -d "$TMP/custom-beta" ] || fail "自定义目录未创建"
git show-ref --verify --quiet refs/heads/fix/beta || fail "自定义前缀未生效"
ok "自定义 --dir / --prefix 生效"

if "$SCRIPT" bogus >/dev/null 2>&1; then fail "未知子命令应失败"; else
  rc=$?
  [ "$rc" = 2 ] || fail "未知子命令退出码应为 2，实际 $rc"
fi
ok "用法错误返回 2"

printf '%s checks passed\n' "$PASS"
