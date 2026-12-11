#!/usr/bin/env bash
# 幂等的「打 tag + 推送」骨架。可移植到任意 git 仓库，需按项目定制 TAG_PREFIX / CHANGELOG。
#
# 用法：
#   ./release.sh v1.2.3                    # 打 tag，消息取自 CHANGELOG 对应条目
#   ./release.sh v1.2.3 -m "说明"          # 指定消息
#   ./release.sh v1.2.3 --dry-run          # 只报告不执行
#   ./release.sh v1.2.3 --at <rev>         # 给指定提交打（默认 HEAD）
#   ./release.sh v1.2.3 --no-push          # 只建本地 tag
#
# 退出码：0 成功（含"已存在/已同步"）；1 状态冲突；2 参数错误。
set -euo pipefail

# ---- 按项目定制 ----
TAG_PREFIX="${TAG_PREFIX:-v}"                 # tag 前缀，如 v / repo-v / docs-v
CHANGELOG="${CHANGELOG:-CHANGELOG.md}"        # 取 tag 消息的文件
REMOTE="${REMOTE:-origin}"
# SSH 卡死要有上界
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=4}"

TAG=""
MSG=""
AT="HEAD"
DRY=0
PUSH=1

usage() { grep -E '^# ' "$0" | sed 's/^# //'; exit 2; }
die()   { echo "error: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    --no-push) PUSH=0; shift ;;
    -m) [ $# -ge 2 ] || usage; MSG="$2"; shift 2 ;;
    --at) [ $# -ge 2 ] || usage; AT="$2"; shift 2 ;;
    --remote) [ $# -ge 2 ] || usage; REMOTE="$2"; shift 2 ;;
    -h|--help) usage ;;
    -*) die "未知参数: $1" ;;
    *) [ -z "$TAG" ] || die "只能指定一个 tag"; TAG="$1"; shift ;;
  esac
done

[ -n "$TAG" ] || usage
case "$TAG" in "$TAG_PREFIX"*) ;; *) die "tag 应以 '$TAG_PREFIX' 开头: $TAG" ;; esac
git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库"

# tag 消息默认取 CHANGELOG 中对应条目的首句
if [ -z "$MSG" ] && [ -f "$CHANGELOG" ]; then
  MSG="$(awk -v tag="[${TAG}]" '
    index($0, tag)==1 {found=1; next}
    found && /^-/ {sub(/^-[[:space:]]*/, ""); print; exit}
  ' "$CHANGELOG")"
fi
[ -n "$MSG" ] || MSG="$TAG"

target_commit="$(git rev-parse "$AT^{commit}" 2>/dev/null)" || die "无法解析提交: $AT"

if [ "$DRY" -eq 1 ]; then
  echo "[dry-run] tag=$TAG commit=$target_commit"
  echo "[dry-run] message=$MSG"
  echo "[dry-run] push=$PUSH remote=$REMOTE"
  exit 0
fi

# 本地已有 tag：指向一致则复用，不一致则报错（绝不移动）
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  local_commit="$(git rev-parse "$TAG^{commit}")"
  [ "$local_commit" = "$target_commit" ] || die "本地 ${TAG} 指向 ${local_commit}，与目标 ${target_commit} 不符；拒绝移动"
  echo "本地 tag $TAG 已存在且指向一致，复用"
else
  git tag -a "$TAG" -m "$MSG" "$target_commit"
  echo "已创建 annotated tag $TAG"
fi

[ "$PUSH" -eq 1 ] || { echo "已跳过推送（--no-push）"; exit 0; }

# 远程已有：指向一致则视为已同步，不一致报错（绝不强推）
remote_line="$(git ls-remote --tags "$REMOTE" "refs/tags/$TAG" 2>/dev/null || true)"
if [ -n "$remote_line" ]; then
  remote_commit="$(printf '%s' "$remote_line" | awk '{print $1}')"
  [ "$remote_commit" = "$target_commit" ] || die "远端 ${TAG} 指向 ${remote_commit}，与目标不符；拒绝强推"
  echo "远端 $TAG 已同步"
else
  git push "$REMOTE" "refs/tags/$TAG"
  echo "已推送 tag $TAG 到 $REMOTE"
fi
