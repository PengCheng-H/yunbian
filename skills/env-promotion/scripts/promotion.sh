#!/usr/bin/env bash
# 环境提升线路检查：check / map / record。
#
# 用法：
#   ./promotion.sh check <from-ref> <to-ref> [--expect-merged] [--strict] [--allow-dirty]
#   ./promotion.sh map [--edges <file>]
#   ./promotion.sh record <from-ref> <to-ref> [--reason 说明] [--operator 人] [--out 文件]
#
# 设计约束：只读。不执行 merge / push / 修改分支与分支保护；结论只报告，动作由人或 CI 完成。
# 退出码：0 通过；1 校验不通过（被拦截）；2 用法错误。
set -euo pipefail

CMD="${1:-}"
if [ $# -gt 0 ]; then shift; fi

usage() { grep -E '^# ' "$0" | sed 's/^# //'; exit 2; }
die()     { echo "error: $*" >&2; exit 1; }
arg_die() { echo "error: $*" >&2; exit 2; }
say()     { printf '%s\n' "$@"; }

[ -n "$CMD" ] || usage
git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库"

REPO_ROOT="$(git rev-parse --show-toplevel)"
GIT_COMMON="$(git rev-parse --git-common-dir)"
case "$GIT_COMMON" in
  /*) GIT_COMMON="$(cd "$GIT_COMMON" && pwd)" ;;
  *)  GIT_COMMON="$(cd "$REPO_ROOT/$GIT_COMMON" && pwd)" ;;
esac
STATE_DIR="$GIT_COMMON/env-promotion"

FROM_REF=""
TO_REF=""
EXPECT_MERGED="no"
STRICT="no"
ALLOW_DIRTY="no"
REASON=""
OPERATOR=""
OUT_FILE=""
EDGES_FILE=""

while [ $# -gt 0 ]; do
  case "$1" in
    --expect-merged) EXPECT_MERGED="yes"; shift ;;
    --strict)        STRICT="yes"; shift ;;
    --allow-dirty)   ALLOW_DIRTY="yes"; shift ;;
    --reason)        [ $# -ge 2 ] || arg_die "--reason 需要说明"; REASON="$2"; shift 2 ;;
    --operator)      [ $# -ge 2 ] || arg_die "--operator 需要人名"; OPERATOR="$2"; shift 2 ;;
    --out)           [ $# -ge 2 ] || arg_die "--out 需要路径"; OUT_FILE="$2"; shift 2 ;;
    --edges)         [ $# -ge 2 ] || arg_die "--edges 需要路径"; EDGES_FILE="$2"; shift 2 ;;
    -h|--help)       usage ;;
    -*) arg_die "未知参数 $1" ;;
    *)
      if [ -z "$FROM_REF" ]; then FROM_REF="$1"
      elif [ -z "$TO_REF" ]; then TO_REF="$1"
      else arg_die "最多两个 ref（got extra: $1）"; fi
      shift ;;
  esac
done

case "$CMD" in
  check|map|record) ;;
  *) arg_die "未知子命令 ${CMD}（可用：check / map / record）" ;;
esac

ref_sha() { git rev-parse --verify "${1}^{commit}" 2>/dev/null; }

require_refs() {
  [ -n "$FROM_REF" ] || arg_die "需要起始 ref（from）"
  [ -n "$TO_REF" ] || arg_die "需要目标 ref（to）"
  ref_sha "$FROM_REF" >/dev/null || die "起始 ref 不存在：$FROM_REF"
  ref_sha "$TO_REF" >/dev/null || die "目标 ref 不存在：$TO_REF"
}

cmd_check() {
  require_refs
  local from_sha to_sha ahead behind dirty fail=0
  from_sha="$(ref_sha "$FROM_REF")"
  to_sha="$(ref_sha "$TO_REF")"

  say "提升边：${FROM_REF} → ${TO_REF}"
  say "起始提交：$(git rev-parse --short "$from_sha")"
  say "目标提交：$(git rev-parse --short "$to_sha")"

  if [ "$ALLOW_DIRTY" = "no" ]; then
    dirty="$(git status --porcelain | wc -l | tr -d ' ')"
    if [ "$dirty" != "0" ]; then
      say "✗ 工作区有 ${dirty} 个未提交路径（提升前应先提交或清理）"
      fail=1
    else
      say "✓ 工作区干净"
    fi
  else
    say "· 跳过工作区检查（--allow-dirty）"
  fi

  if [ "$EXPECT_MERGED" = "yes" ]; then
    if git merge-base --is-ancestor "$from_sha" "$to_sha" 2>/dev/null; then
      say "✓ 已合并：${FROM_REF} 已是 ${TO_REF} 的祖先"
    else
      say "✗ 尚未合并：${FROM_REF} 仍有提交不在 ${TO_REF} 中"
      fail=1
    fi
    [ "$fail" = "0" ] || return 1
    say "结论：通过"
    return 0
  fi

  ahead="$(git rev-list --count "${to_sha}..${from_sha}" 2>/dev/null || echo 0)"
  behind="$(git rev-list --count "${from_sha}..${to_sha}" 2>/dev/null || echo 0)"

  say "待提升提交数：${ahead}"
  say "目标独有提交数：${behind}"

  if [ "$ahead" = "0" ]; then
    say "结论：无需提升（${TO_REF} 已包含 ${FROM_REF} 的全部提交）"
    # 早退也必须带上前面的判据结论：脏工作区仍是问题，不能因为"没东西可提升"就放行
    [ "$fail" = "0" ] || { say "但前置判据未通过，整体仍算被拦截"; return 1; }
    return 0
  fi

  if [ "$behind" = "0" ]; then
    say "✓ 可快进（fast-forward），无分叉"
  else
    say "! 已分叉：${TO_REF} 有 ${behind} 个 ${FROM_REF} 没有的提交——提升将产生真实合并"
    say "  先确认这些提交是否应存在；跨级或反向合并请对照拓扑与回灌规则"
    if [ "$STRICT" = "yes" ]; then
      say "✗ --strict：存在分叉，拒绝提升"
      fail=1
    fi
  fi

  if [ "$fail" = "0" ]; then
    say "结论：通过"
    return 0
  fi
  say "结论：被拦截"
  return 1
}

cmd_map() {
  local f="$EDGES_FILE"
  if [ -z "$f" ]; then f="$STATE_DIR/edges.conf"; fi
  if [ ! -f "$f" ]; then
    say "（未找到边定义文件：${f}）"
    say ""
    say "建立一份，每行一条边："
    say "  task/*   -> develop"
    say "  develop  -> release/*"
    say "  release/* -> main"
    say "  main     -> 生产"
    say ""
    say "写入：mkdir -p ${STATE_DIR} && \$EDITOR ${STATE_DIR}/edges.conf"
    return 0
  fi
  say "提升边（来自 ${f}）："
  grep -vE '^[[:space:]]*(#|$)' "$f" | while IFS= read -r line; do
    printf '  %s\n' "$line"
  done
}

cmd_record() {
  require_refs
  local from_sha to_sha ts
  from_sha="$(ref_sha "$FROM_REF")"
  to_sha="$(ref_sha "$TO_REF")"
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  [ -n "$OPERATOR" ] || OPERATOR="${USER:-unknown}"

  local body
  body="$(
    printf '# 环境提升记录 — %s → %s\n\n' "$FROM_REF" "$TO_REF"
    printf '| 字段 | 内容 |\n|------|------|\n'
    printf '| 提升边 | `%s` → `%s` |\n' "$FROM_REF" "$TO_REF"
    printf '| 目标提交 | `%s` |\n' "$to_sha"
    printf '| 起始提交 | `%s` |\n' "$from_sha"
    printf '| 触发原因 | %s |\n' "${REASON:-（待填）}"
    printf '| 执行人 | %s |\n' "$OPERATOR"
    printf '| 执行时间 | %s |\n' "$ts"
    printf '| 门禁结论 | （待填：CI / 测试 / 审查） |\n'
    printf '| 签核人 | （待填） |\n'
    printf '| 回滚点 | `%s` |\n\n' "$(git rev-parse --short "$to_sha")"
    printf '## 改动范围\n\n'
    git log --oneline "${from_sha}..${to_sha}" 2>/dev/null | sed 's/^/- /' || printf -- '- （无）\n'
    printf '\n## 回灌安排\n\n（若含 hotfix 或需回灌，填写目标分支、方式、状态；否则写「不需要」）\n'
  )"

  if [ -n "$OUT_FILE" ]; then
    case "$OUT_FILE" in
      /*) ;;
      *) OUT_FILE="$(pwd)/$OUT_FILE" ;;
    esac
    [ -e "$OUT_FILE" ] && die "文件已存在，拒绝覆盖：$OUT_FILE"
    mkdir -p "$(dirname "$OUT_FILE")"
    printf '%s\n' "$body" > "$OUT_FILE"
    say "已写入提升记录：$OUT_FILE"
  else
    printf '%s\n' "$body"
  fi
}

case "$CMD" in
  check)  cmd_check ;;
  map)    cmd_map ;;
  record) cmd_record ;;
esac