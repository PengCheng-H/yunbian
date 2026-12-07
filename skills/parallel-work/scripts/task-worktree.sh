#!/usr/bin/env bash
# 任务分支 + worktree 管理：new / list / status / close。
#
# 用法：
#   ./task-worktree.sh new <task-id> [--topic "任务主题"] [--base main] [--dir /abs/path] [--prefix task]
#   ./task-worktree.sh list
#   ./task-worktree.sh status <task-id>
#   ./task-worktree.sh close <task-id>
#
# 设计约束：幂等；台账只在 .git/parallel-work/；close 只移除干净 worktree，不删分支、不 force push。
# 退出码：0 成功；1 状态冲突/拒绝；2 用法错误。
set -euo pipefail

CMD="${1:-}"
if [ $# -gt 0 ]; then shift; fi

usage() { grep -E '^# ' "$0" | sed 's/^# //'; exit 2; }
die()   { echo "error: $*" >&2; exit 1; }
arg_die() { echo "error: $*" >&2; exit 2; }
say()   { printf '%s\n' "$@"; }

[ -n "$CMD" ] || usage
git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库"

REPO_ROOT="$(git rev-parse --show-toplevel)"
GIT_COMMON="$(git rev-parse --git-common-dir)"
case "$GIT_COMMON" in
  /*) GIT_COMMON="$(cd "$GIT_COMMON" && pwd)" ;;
  *)  GIT_COMMON="$(cd "$REPO_ROOT/$GIT_COMMON" && pwd)" ;;
esac
STATE_DIR="$GIT_COMMON/parallel-work"

PREFIX="task"
BASE_REF=""
DIR_ARG=""
TOPIC=""
TASK=""

while [ $# -gt 0 ]; do
  case "$1" in
    --base)   [ $# -ge 2 ] || arg_die "--base 需要一个 ref"; BASE_REF="$2"; shift 2 ;;
    --dir)    [ $# -ge 2 ] || arg_die "--dir 需要一个路径"; DIR_ARG="$2"; shift 2 ;;
    --prefix) [ $# -ge 2 ] || arg_die "--prefix 需要一个前缀"; PREFIX="$2"; shift 2 ;;
    --topic)  [ $# -ge 2 ] || arg_die "--topic 需要内容"; TOPIC="$2"; shift 2 ;;
    -h|--help) usage ;;
    -*) arg_die "未知参数 $1" ;;
    *) [ -z "$TASK" ] || arg_die "只能指定一个 task-id"; TASK="$1"; shift ;;
  esac
done

case "$PREFIX" in
  ''|*[!a-z0-9-]*) arg_die "--prefix 只允许小写字母/数字/连字符" ;;
esac
case "$CMD" in
  new|list|status|close) ;;
  *) arg_die "未知子命令 ${CMD}（可用：new / list / status / close）" ;;
esac

manifest() { printf '%s/%s.env\n' "$STATE_DIR" "$TASK"; }

manifest_get() {
  local f="$1" key="$2"
  grep "^${key}=" "$f" 2>/dev/null | head -1 | sed "s/^${key}=//"
}

load() {
  local f
  f="$(manifest)"
  [ -f "$f" ] || die "找不到任务台账：$f"
  task_id="$(manifest_get "$f" task_id)"
  branch="$(manifest_get "$f" branch)"
  path="$(manifest_get "$f" path)"
  base_ref="$(manifest_get "$f" base_ref)"
  base_sha="$(manifest_get "$f" base_sha)"
  status="$(manifest_get "$f" status)"
  [ -n "$task_id" ] && [ -n "$branch" ] && [ -n "$path" ] \
    || die "台账字段不完整：$f"
}

same_repo() {
  local d="$1" c
  [ -d "$d" ] || return 1
  c="$(git -C "$d" rev-parse --git-common-dir 2>/dev/null || true)"
  [ -n "$c" ] || return 1
  case "$c" in
    /*) c="$(cd "$c" && pwd)" ;;
    *)  c="$(cd "$d/$c" && pwd)" ;;
  esac
  [ "$c" = "$GIT_COMMON" ]
}

remote_base() {
  local br
  br="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [ -n "$br" ]; then printf '%s\n' "$br"; return 0; fi
  for br in main master; do
    if git show-ref --verify --quiet "refs/remotes/origin/$br"; then
      printf 'origin/%s\n' "$br"
      return 0
    fi
  done
  return 1
}

write_manifest() {
  local f tmp
  f="$(manifest)"
  mkdir -p "$STATE_DIR"
  tmp="${f}.$$"
  {
    printf 'task_id=%s\n' "$TASK"
    printf 'branch=%s\n' "$branch"
    printf 'path=%s\n' "$worktree"
    printf 'base_ref=%s\n' "$base_ref"
    printf 'base_sha=%s\n' "$base_sha"
    printf 'topic=%s\n' "$topic"
    printf 'status=%s\n' "$status"
    printf 'created_at=%s\n' "$created_at"
  } > "$tmp"
  mv "$tmp" "$f"
}

update_status() {
  local f tmp s="$1"
  f="$(manifest)"
  tmp="${f}.$$"
  grep -v '^status=' "$f" > "$tmp" || true
  grep -v '^closed_at=' "$tmp" > "${tmp}.2" || true
  printf 'status=%s\n' "$s" >> "${tmp}.2"
  if [ "$s" = "closed" ]; then
    printf 'closed_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "${tmp}.2"
  fi
  mv "${tmp}.2" "$f"
  rm -f "$tmp"
}

cmd_new() {
  [ -n "$TASK" ] || arg_die "new 需要 task-id"
  printf '%s' "$TASK" | grep -qE '^[a-z0-9][a-z0-9-]{0,47}$' \
    || arg_die "task-id 只能是小写字母/数字/连字符，且 ≤48 字符"
  case "$TOPIC" in *$'\n'*) arg_die "--topic 不能包含换行" ;; esac

  local branch worktree f
  branch="${PREFIX}/${TASK}"
  if [ -n "$DIR_ARG" ]; then
    case "$DIR_ARG" in
      /*) worktree="$DIR_ARG" ;;
      *)  worktree="$(cd "$(dirname "$DIR_ARG")" 2>/dev/null && pwd)/$(basename "$DIR_ARG")" ;;
    esac
  else
    worktree="$(dirname "$REPO_ROOT")/$(basename "$REPO_ROOT")-${PREFIX}-${TASK}"
  fi

  f="$(manifest)"
  if [ -f "$f" ]; then
    local old_branch old_path
    old_branch="$(manifest_get "$f" branch)"
    old_path="$(manifest_get "$f" path)"
    if [ "$old_branch" = "$branch" ] && [ "$old_path" = "$worktree" ] \
       && git show-ref --verify --quiet "refs/heads/$branch" && same_repo "$worktree"; then
      say "worktree 已存在：${worktree}（分支 ${branch}），幂等返回"
      return 0
    fi
    die "task-id 已有台账但与当前参数不一致：$f"
  fi

  if git show-ref --verify --quiet "refs/heads/$branch"; then
    die "分支已存在但无本 skill 台账，拒绝接管：$branch"
  fi
  if [ -e "$worktree" ]; then
    die "目录已存在，拒绝覆盖：$worktree"
  fi

  if [ -z "$BASE_REF" ]; then
    git fetch -q origin 2>/dev/null || true
    BASE_REF="$(remote_base || true)"
    [ -n "$BASE_REF" ] || BASE_REF="HEAD"
  fi
  git rev-parse --verify "${BASE_REF}^{commit}" >/dev/null 2>&1 \
    || die "基线不存在：$BASE_REF"

  local base_ref="$BASE_REF" topic="$TOPIC" status="active" created_at
  local base_sha
  base_sha="$(git rev-parse "${BASE_REF}^{commit}")"
  created_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  mkdir -p "$(dirname "$worktree")"
  git worktree add -q "$worktree" -b "$branch" "$base_sha" \
    || die "建 worktree 失败（分支或目录冲突？）"

  write_manifest
  say "已建任务空间：$worktree"
  say "分支：${branch}（基线 $base_ref @ $(git rev-parse --short "$base_sha")）"
  say "下一步：cd ${worktree}；按 .env.example 补环境；只提交自己的路径。"
}

cmd_list() {
  mkdir -p "$STATE_DIR"
  local found=0 f task branch path status mark
  for f in "$STATE_DIR"/*.env; do
    [ -f "$f" ] || continue
    found=1
    task="$(grep '^task_id=' "$f" | head -1 | sed 's/^task_id=//')"
    branch="$(grep '^branch=' "$f" | head -1 | sed 's/^branch=//')"
    path="$(grep '^path=' "$f" | head -1 | sed 's/^path=//')"
    status="$(grep '^status=' "$f" | head -1 | sed 's/^status=//')"
    if [ "$status" = "closed" ]; then mark="closed"
    elif same_repo "$path"; then mark="active"
    else mark="MISSING"; fi
    printf '%s\t%s\t%s\t%s\n' "$task" "$branch" "$path" "$mark"
  done
  [ "$found" = "1" ] || say "（暂无任务工作区）"
}

cmd_status() {
  load
  if [ "${status:-}" = "closed" ]; then say "任务已关闭：$task_id"; return 0; fi
  same_repo "$path" || die "worktree 不存在或不属于本仓库：$path"

  local dirty counts
  dirty="$(git -C "$path" status --porcelain | wc -l | tr -d ' ')"
  counts="$(git -C "$path" rev-list --left-right --count "${base_ref}...${branch}" 2>/dev/null || true)"
  say "task: $task_id"
  say "branch: $branch"
  say "worktree: $path"
  say "base: ${base_ref} @ ${base_sha}"
  say "未提交路径数: $dirty"
  say "基线独有 / 本分支独有: ${counts:-不可用}"
}

cmd_close() {
  load
  [ "${status:-}" = "active" ] || die "任务已关闭：$task_id"
  same_repo "$path" || die "worktree 不存在或不属于本仓库：$path"

  local dirty
  dirty="$(git -C "$path" status --porcelain | wc -l | tr -d ' ')"
  [ "$dirty" = "0" ] || die "worktree 有 $dirty 个未提交路径，先处理再关闭"

  local merged="no"
  if git merge-base --is-ancestor "$branch" "$base_ref" 2>/dev/null; then
    merged="yes"
  fi

  git worktree remove "$path"
  update_status "closed"
  say "已关闭 worktree：$path"
  if [ "$merged" = "yes" ]; then
    say "分支已并入 ${base_ref}，可安全删除：git branch -d $branch"
  else
    say "分支仍有未并入提交，已保留：$branch"
  fi
}

case "$CMD" in
  new)    cmd_new ;;
  list)   cmd_list ;;
  status) [ -n "$TASK" ] || arg_die "status 需要 task-id"; cmd_status ;;
  close)  [ -n "$TASK" ] || arg_die "close 需要 task-id"; cmd_close ;;
esac
