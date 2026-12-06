#!/usr/bin/env bash
# 发版后补推分支骨架。release.sh 只推 tag、不推分支，漏推会让远端分支落后一个提交。
#
# 用法：
#   ./push-main.sh                    # 推送当前分支到 REMOTE
#   ./push-main.sh --dry-run          # 只报告
#   ./push-main.sh --branch develop   # 指定分支
#
# 退出码：0 成功（含"无需推送"）；1 状态冲突（远端领先/分叉）；2 参数错误。
set -euo pipefail

REMOTE="${REMOTE:-origin}"
BRANCH="${BRANCH:-$(git branch --show-current 2>/dev/null || true)}"
DRY=0

usage() { grep -E '^# ' "$0" | sed 's/^# //'; exit 2; }
die()   { echo "error: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    --remote) [ $# -ge 2 ] || usage; REMOTE="$2"; shift 2 ;;
    --branch) [ $# -ge 2 ] || usage; BRANCH="$2"; shift 2 ;;
    -h|--help) usage ;;
    *) die "未知参数: $1" ;;
  esac
done

[ -n "$BRANCH" ] || die "无法确定当前分支，请用 --branch 指定"
git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库"
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=4}"

local_head="$(git rev-parse HEAD)"
remote_ref="refs/heads/$BRANCH"
remote_line="$(git ls-remote --heads "$REMOTE" "$remote_ref" 2>/dev/null || true)"

if [ "$DRY" -eq 1 ]; then
  echo "[dry-run] push $BRANCH -> $REMOTE  local=$local_head"
  [ -n "$remote_line" ] && echo "[dry-run] remote=$(printf '%s' "$remote_line" | awk '{print $1}')" \
                        || echo "[dry-run] remote=<不存在>"
  exit 0
fi

if [ -z "$remote_line" ]; then
  git push -u "$REMOTE" "$BRANCH"
  echo "已推送新分支 $BRANCH 到 $REMOTE"
  exit 0
fi

remote_head="$(printf '%s' "$remote_line" | awk '{print $1}')"
[ "$remote_head" = "$local_head" ] && { echo "已同步，无需推送"; exit 0; }

# 只允许快进：远端提交必须是本地 HEAD 的祖先
if git merge-base --is-ancestor "$remote_head" "$local_head"; then
  git push "$REMOTE" "$BRANCH"
  echo "已快进推送 $BRANCH 到 $REMOTE"
else
  die "远端 $BRANCH ($remote_head) 领先或已分叉，拒绝推送；请先拉取并处理，绝不 force push"
fi

# 推后校验
verify_line="$(git ls-remote --heads "$REMOTE" "$remote_ref" 2>/dev/null || true)"
verify_head="$(printf '%s' "$verify_line" | awk '{print $1}')"
[ "$verify_head" = "$local_head" ] || die "推送后校验失败：远端=$verify_head 本地=$local_head"
echo "校验通过：远端与本地 HEAD 一致"
