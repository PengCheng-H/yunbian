#!/usr/bin/env bash
# 版本号抢占骨架：用远端 refs 当分布式锁（CAS），多会话/多 Agent 不抢同一个号。
#
# 用法：
#   ./version-claim.sh claim v1.2.0 --topic "支付回调补重试"   # 先占号，成功才能开工
#   ./version-claim.sh next                                     # 看下一个可用号
#   ./version-claim.sh land v1.2.0                              # 打完 tag 后登记落地
#
# 前提：项目有一份版本登记表（默认 docs/versions/registry.md），本脚本只改这一个文件。
# 退出码：0 成功；1 抢占失败/状态冲突；2 参数错误。
set -euo pipefail

REGISTRY="${REGISTRY:-docs/versions/registry.md}"
REMOTE="${REMOTE:-origin}"
BRANCH="${BRANCH:-$(git branch --show-current 2>/dev/null || true)}"
ACTION="${1:-}"
shift 2>/dev/null || true

usage() { grep -E '^# ' "$0" | sed 's/^# //'; exit 2; }
die()   { echo "error: $*" >&2; exit 1; }

[ -n "$ACTION" ] || usage
git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库"
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=4}"

case "$ACTION" in
  next)
    # 从已有 tag 推断下一个 PATCH 号（示意逻辑，按项目 tag 前缀调整）
    latest="$(git tag -l 'v*' | sort -V | tail -1)"
    case "$latest" in
      v*.*.*)
        major="$(printf '%s' "$latest" | cut -d. -f1 | tr -d v)"
        minor="$(printf '%s' "$latest" | cut -d. -f2)"
        patch="$(printf '%s' "$latest" | cut -d. -f3)"
        echo "v${major}.${minor}.$((patch + 1))"
        ;;
      *) echo "v0.1.0" ;;
    esac
    ;;
  claim)
    VERSION="${1:-}"; shift 2>/dev/null || true
    TOPIC=""
    while [ $# -gt 0 ]; do
      case "$1" in --topic) [ $# -ge 2 ] || usage; TOPIC="$2"; shift 2 ;; *) shift ;; esac
    done
    [ -n "$VERSION" ] || usage
    [ -f "$REGISTRY" ] || die "缺版本登记表: ${REGISTRY}（先用 eng-doc-system 初始化骨架）"
    if git tag -l "$VERSION" | grep -q .; then die "$VERSION 已有 tag，不可再占"; fi
    if grep -q "$VERSION" "$REGISTRY"; then die "$VERSION 已在登记表中（可能已被别人占）"; fi

    # 只改登记表一个文件，不碰工作区其它内容
    printf '\n| %s | 占用中 | %s | <!-- TODO: 负责人 --> |\n' "$VERSION" "$TOPIC" >> "$REGISTRY"
    git add "$REGISTRY"
    git commit -m "claim $VERSION: ${TOPIC:-占位}" || die "占号提交失败"
    # 关键：推送被 non-fast-forward 拒绝 = 有人先占了 = CAS 失败
    if git push "$REMOTE" "HEAD:$BRANCH"; then
      echo "已占号 ${VERSION}（远端登记成功）"
    else
      echo "占号失败：远端已被别人更新，请重新拉取并换号" >&2
      git reset --soft HEAD~1 || true
      exit 1
    fi
    ;;
  land)
    VERSION="${1:-}"; [ -n "$VERSION" ] || usage
    [ -f "$REGISTRY" ] || die "缺版本登记表: $REGISTRY"
    # 把"占用中"改为"已落地"（示意：按实际表格格式定制）
    tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
    sed "s/| $VERSION | 占用中 /| $VERSION | 已落地 /" "$REGISTRY" > "$tmp" || die "更新失败"
    mv "$tmp" "$REGISTRY"
    git add "$REGISTRY"
    git commit -m "land $VERSION" || die "落地提交失败"
    git push "$REMOTE" "HEAD:$BRANCH" || die "落地登记推送失败"
    echo "已登记落地 $VERSION"
    ;;
  *) usage ;;
esac
