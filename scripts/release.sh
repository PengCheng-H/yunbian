#!/usr/bin/env bash
# 幂等的「打 annotated tag + 推送」——重复执行不会报 "tag already exists"。
#
# 用法：
#   ./scripts/release.sh repo-v1.1.4                      # 消息自动取自 CHANGELOG 对应条目
#   ./scripts/release.sh repo-v1.1.4 -m "说明文字"         # 指定消息
#   ./scripts/release.sh repo-v1.1.4 --at <rev>           # 给指定提交打（默认 HEAD）
#   ./scripts/release.sh repo-v1.1.4 --dry-run            # 只报告将要做什么
#   ./scripts/release.sh repo-v1.1.4 --no-push            # 只建本地 tag
#
# 为什么要有这个脚本（而不是直接 git tag -a）：
#   1) 宿主环境可能重复执行同一条命令（本项目实测：一次调用内 tag 对象被创建，
#      随后同一条命令又被执行一次，第二次撞上 "already exists" 而中断整条 && 链）。
#   2) tag 与 push 拆成可独立重入的两步：任何一步失败，重跑即可收敛。
#   3) 只往前推、绝不移动已存在的 tag；远程若已有同名 tag 指向别的提交，直接报错等人判断。
#
# 退出码：0 成功（含「已存在/已同步，无操作」）；1 状态冲突；2 参数错误。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# SSH 卡死要有上界，否则一个挂起的 push 会让整条命令挂几分钟
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=4}"

TAG=""
MSG=""
AT="HEAD"
REMOTE="origin"
DRY=0
DO_PUSH=1

usage() { sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
err() { echo "error: $*" >&2; exit 2; }   # 参数/用法错误
die() { echo "error: $*" >&2; exit 1; }   # 仓库状态冲突
say() { echo "  $*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -m|--message)
      [ $# -ge 2 ] && [ -n "$2" ] || err "-m 需要一个非空消息"
      MSG="$2"; shift 2 ;;
    --at)
      [ $# -ge 2 ] && [ -n "$2" ] || err "--at 需要一个非空 git 引用"
      AT="$2"; shift 2 ;;
    --remote)
      [ $# -ge 2 ] && [ -n "$2" ] || err "--remote 需要一个非空远程名"
      REMOTE="$2"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    --no-push) DO_PUSH=0; shift ;;
    -*) err "未知参数 $1" ;;
    *)
      [ -z "$TAG" ] || err "只能指定一个 tag"
      TAG="$1"; shift ;;
  esac
done

# 参数空值必须在**动仓库之前**拦下，退货用码 2（用法错误）而不是后面某处的 1。
# 空 MSG 尤其危险：`-m ""` 此前会被当成「没给消息」，静默回退到从 CHANGELOG
# 推导并继续打 tag——用户以为自己指定了消息，实际打出的是别的文本。
case "$MSG" in ''|*[![:space:]]*) ;; *) err "-m 消息不能全是空白" ;; esac
case "$AT" in ''|*[![:space:]]*) ;; *) err "--at 引用不能全是空白" ;; esac
case "$REMOTE" in ''|*[![:space:]]*) ;; *) err "--remote 名称不能全是空白" ;; esac

[ -n "$TAG" ] || { usage; exit 2; }
case "$TAG" in ''|*[![:space:]]*) ;; *) err "tag 名不能全是空白" ;; esac
printf '%s' "$TAG" | grep -Eq '^repo-v[0-9]+\.[0-9]+\.[0-9]+$' \
  || err "tag 名须形如 repo-vX.Y.Z（当前：${TAG}）"

git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库：${REPO_ROOT}"
TARGET="$(git rev-parse --verify "${AT}^{commit}" 2>/dev/null)" || die "无法解析引用：${AT}"
TARGET_SHORT="$(git rev-parse --short "$TARGET")"

# 消息：优先 -m；否则取 CHANGELOG 里 [tag] 标题（纯日期时取该节第一条目）；
# 条目首句以冒号收尾（内容全在子项里）时把子项补上，避免 tag 消息断在半句。
derive_msg() {
  local tag="$1" file="${REPO_ROOT}/CHANGELOG.md" head bullet
  [ -f "$file" ] || return 1
  head="$(awk -v t="## [${tag}]" '
    index($0, t) == 1 { print substr($0, length(t) + 1); exit }' "$file")"
  [ -n "$head" ] || return 1
  head="$(printf '%s' "$head" | sed 's/^[[:space:]]*-[[:space:]]*//; s/[[:space:]]*$//')"
  case "$head" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
      bullet="$(awk -v t="## [${tag}]" '
        index($0, t) == 1 { inside = 1; next }
        inside && /^## / { exit }
        inside && !got && /^[-*] / {
          s = $0; sub(/^[-*][ ]+/, "", s); sub(/[[:space:]]+$/, "", s)
          first = s; got = 1
          if (s ~ /[：:]$/) sub_need = 1
          next
        }
        inside && sub_need && /^[[:space:]]+[-*] / {
          raw = $0
          match(raw, /^[[:space:]]+/)
          if (ind == 0) ind = RLENGTH
          if (RLENGTH != ind) next
          s = raw; sub(/^[[:space:]]+[-*][ ]+/, "", s); sub(/[[:space:]]+$/, "", s)
          if (n >= 2) next
          cand = (n == 0) ? first s : out "；" s
          if (n > 0 && length(cand) > 240) next
          out = cand; n++
        }
        END {
          if (!got) exit
          if (sub_need && n > 0) { print out } else { print first }
        }' "$file")"
      head="$bullet" ;;
  esac
  [ -n "$head" ] || return 1
  printf '%s' "$head" | sed 's/[*`]//g'
}

if [ -z "$MSG" ]; then
  NEW_MSG="$(derive_msg "$TAG" || true)"
  if [ -n "$NEW_MSG" ]; then MSG="${TAG}: ${NEW_MSG}"; else MSG="${TAG}"; fi
fi

if [ "$DRY" = "1" ]; then echo "（dry-run：不写入、不推送）"; fi
echo "release: ${TAG}"
say "目标提交: ${TARGET_SHORT} $(git log -1 --pretty=%s "$TARGET" | cut -c1-60)"

# tag 指向提交而非工作区，有未提交改动时提醒
if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
  say "! 工作区有未提交改动（tag 只会指向已提交内容）"
fi

LOCAL_SHA=""
LOCAL_COMMIT=""
if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null 2>&1; then
  LOCAL_SHA="$(git rev-parse "refs/tags/${TAG}")"
  LOCAL_COMMIT="$(git rev-parse "refs/tags/${TAG}^{}")"
  if [ "$LOCAL_COMMIT" != "$TARGET" ]; then
    echo "error: 本地已存在 ${TAG}，指向 $(git rev-parse --short "$LOCAL_COMMIT")，不是 ${TARGET_SHORT}" >&2
    echo "       不会移动已存在的 tag。换一个版本号，或确认后 git tag -d ${TAG} 再重建。" >&2
    exit 1
  fi
  say "本地 tag 已存在且指向同一提交 → 跳过创建（$(git rev-parse --short "$LOCAL_SHA")）"
elif [ "$DRY" = "1" ]; then
  LOCAL_COMMIT="$TARGET"
  say "将创建 annotated tag（消息：${MSG}）"
else
  git tag -a "$TAG" "$TARGET" -m "$MSG"
  LOCAL_SHA="$(git rev-parse "refs/tags/${TAG}")"
  LOCAL_COMMIT="$TARGET"
  say "已创建 annotated tag（$(git rev-parse --short "$LOCAL_SHA")）"
fi

if [ "$DO_PUSH" = "0" ]; then
  say "已指定 --no-push，跳过推送"
  exit 0
fi

REMOTE_SHA=""
REMOTE_COMMIT=""
query_remote() {
  local out
  out="$(git ls-remote --tags "$REMOTE" "refs/tags/${TAG}" "refs/tags/${TAG}^{}" 2>/dev/null || true)"
  REMOTE_SHA="$(printf '%s\n' "$out" | awk -v t="refs/tags/${TAG}" '$2 == t { print $1; exit }')"
  REMOTE_COMMIT="$(printf '%s\n' "$out" | awk -v t="refs/tags/${TAG}^{}" '$2 == t { print $1; exit }')"
}

query_remote
NEED_PUSH=0
if [ -z "$REMOTE_SHA" ]; then
  NEED_PUSH=1
elif [ -n "$LOCAL_SHA" ] && [ "$REMOTE_SHA" = "$LOCAL_SHA" ]; then
  say "远程已同步，无需推送"
elif [ -n "$REMOTE_COMMIT" ] && [ "$REMOTE_COMMIT" = "$TARGET" ]; then
  say "! 远程已有同名 tag 指向同一提交（tag 对象不同：消息/签名字节差异），保留远程版本，不覆盖"
else
  echo "error: 远程 ${REMOTE} 已有 ${TAG}，指向 $(git rev-parse --short "${REMOTE_COMMIT:-$REMOTE_SHA}")，与本地 $(git rev-parse --short "${LOCAL_COMMIT:-$TARGET}") 不一致" >&2
  echo "       不会强推覆盖。请换新版本号，或人工处理远程 tag。" >&2
  exit 1
fi

if [ "$DRY" = "1" ]; then
  if [ "$NEED_PUSH" = "1" ]; then say "将推送 tag 到 ${REMOTE}"; else say "远程已是最新"; fi
  exit 0
fi

if [ "$NEED_PUSH" = "1" ]; then
  pushlog="$(mktemp)"
  ok=0
  for attempt in 1 2; do
    # 幂等：远程已有同内容 tag 时 git push 返回 up-to-date（exit 0）
    if git push "$REMOTE" "refs/tags/${TAG}" >"$pushlog" 2>&1; then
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
  [ "$ok" = "1" ] || die "推送 ${TAG} 失败"
fi

# 终态校验：远程必须存在，且指向同一提交
query_remote
[ -n "$REMOTE_SHA" ] || die "推送后远程仍找不到 ${TAG}"
if [ "$REMOTE_SHA" != "$LOCAL_SHA" ]; then
  if [ -n "$REMOTE_COMMIT" ] && [ "$REMOTE_COMMIT" = "$TARGET" ]; then
    say "! 远程 tag 对象与本地不同，但指向同一提交，视为已同步"
  else
    die "远程 tag 对象 $(git rev-parse --short "$REMOTE_SHA") 与本地 $(git rev-parse --short "$LOCAL_SHA") 不一致"
  fi
fi

echo ""
say "完成：${TAG}"
say "  tag 对象: $(git rev-parse --short "$LOCAL_SHA")"
say "  指向提交: ${TARGET_SHORT}"
say "  远程: ${REMOTE}/refs/tags/${TAG} 已同步"
