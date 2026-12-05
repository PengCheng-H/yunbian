#!/usr/bin/env bash
# 发版后把 main 推到 origin —— 幂等、可重跑，契约与 release.sh 对齐。
# release.sh 只负责 tag；分支推送是独立动作，由本脚本补上（repo-v1.1.17 踩过坑）。
#
# 用法：
#   ./scripts/push-main.sh                    # 推 main 到 origin
#   ./scripts/push-main.sh --dry-run          # 只报告将要做什么
#   ./scripts/push-main.sh --remote upstream  # 指定远端
#   ./scripts/push-main.sh --branch main      # 指定分支（默认 main）
#
# 安全契约：绝不 force push；远端领先/分叉时报错退出，等人处理。
# 退出码：0 成功（含"已同步，无需推送"）／1 状态冲突／2 参数错误。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# SSH 卡死要有上界（与 release.sh 一致）
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=4}"

REMOTE="origin"
BRANCH="main"
DRY=0

usage() { sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
err() { echo "error: $*" >&2; exit 2; }
die() { echo "error: $*" >&2; exit 1; }
say() { echo "  $*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    --remote)
      [ $# -ge 2 ] && [ -n "$2" ] || err "--remote 需要一个非空远端名"
      REMOTE="$2"; shift 2 ;;
    --branch)
      [ $# -ge 2 ] && [ -n "$2" ] || err "--branch 需要一个非空分支名"
      BRANCH="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) err "未知参数 $1" ;;
    *) err "多余参数 $1" ;;
  esac
done

git rev-parse --git-dir >/dev/null 2>&1 || die "不在 git 仓库里：$(pwd)"

LOCAL="$(git rev-parse --verify "refs/heads/${BRANCH}" 2>/dev/null || true)"
[ -n "$LOCAL" ] || die "本地没有分支 ${BRANCH}"

query_remote() {
  git ls-remote --heads "$REMOTE" "refs/heads/${BRANCH}" 2>/dev/null \
    | awk -v t="refs/heads/${BRANCH}" '$2 == t { print $1; exit }'
}

REMOTE_SHA="$(query_remote)" || die "查询远端 ${REMOTE} 失败（网络或权限）"

echo "push-main: ${BRANCH} -> ${REMOTE}"
say "本地 ${BRANCH}: $(git rev-parse --short "$LOCAL")"

if [ -z "$REMOTE_SHA" ]; then
  say "远端无 ${BRANCH} 分支 → 首次推送"
  NEED_PUSH=1
elif [ "$REMOTE_SHA" = "$LOCAL" ]; then
  say "远端已同步（$(printf '%s' "$REMOTE_SHA" | cut -c1-7)）→ 无需推送"
  exit 0
else
  say "远端 ${BRANCH}: $(printf '%s' "$REMOTE_SHA" | cut -c1-7)"
  # ls-remote 拿到的是远端引用，本地未必有这个对象；先确认再判断祖先关系。
  git cat-file -e "${REMOTE_SHA}^{commit}" 2>/dev/null \
    || die "远端提交不在本地；请先 git fetch ${REMOTE} ${BRANCH} 再重试"
  if git merge-base --is-ancestor "$REMOTE_SHA" "$LOCAL" 2>/dev/null; then
    NEED_PUSH=1
  else
    die "本地 ${BRANCH} 与远端分叉或落后；请先 git fetch + rebase。本脚本绝不 force push"
  fi
fi

if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
  say "! 工作区有未提交改动（本脚本只推已提交的 ${BRANCH}）"
fi

if [ "$DRY" = "1" ]; then
  echo "（dry-run：不推送）"
  exit 0
fi

pushlog="$(mktemp)"
ok=0
for attempt in 1 2; do
  if git push "$REMOTE" "refs/heads/${BRANCH}:refs/heads/${BRANCH}" >"$pushlog" 2>&1; then
    grep -vE '^(Counting|Compressing|Writing|Total|remote:)' "$pushlog" | tail -4 || true
    ok=1
    break
  fi
  if [ "$attempt" = "1" ]; then
    say "推送失败，2 秒后重试一次：$(tail -1 "$pushlog")"
    sleep 2
  fi
done
rm -f "$pushlog"
[ "$ok" = "1" ] || die "推送 ${REMOTE}/${BRANCH} 失败"

FINAL="$(query_remote)"
[ "$FINAL" = "$LOCAL" ] || die "推送后远端 ${REMOTE}/${BRANCH} 为 ${FINAL:-<none>}，与本地 ${LOCAL} 不一致"

echo ""
say "完成：${REMOTE}/${BRANCH} 已同步到 $(git rev-parse --short "$LOCAL")"
