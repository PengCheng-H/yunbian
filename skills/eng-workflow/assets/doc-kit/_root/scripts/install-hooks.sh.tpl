#!/usr/bin/env bash
# 安装流程门禁 hook 到 .git/hooks/。可反复运行（幂等，只覆盖由本脚本装的那两个文件）。
#
#   ./scripts/install-hooks.sh            # 安装
#   ./scripts/install-hooks.sh --check    # 只看装了没有，不改动
#   ./scripts/install-hooks.sh --remove   # 卸载（只删本脚本装的）
#
# 已存在**非本脚本安装**的 pre-commit / pre-push 时，默认不覆盖：
# 先备份成 <hook>.bak.<时间戳> 再装，避免把别人写的 hook 悄悄弄丢。
set -uo pipefail

HOOKS_DIR="$(git rev-parse --git-common-dir 2>/dev/null)/hooks"
case "$HOOKS_DIR" in
  /*) ;;
  *) HOOKS_DIR="$(pwd)/${HOOKS_DIR}" ;;
esac
SRC="$(cd "$(dirname "$0")" && pwd)/githook-gate.sh"
MARK="# managed-by: install-hooks.sh (eng-workflow)"
# skill 改过名（eng-doc-system → eng-workflow，repo-v1.1.48）。判定"这个 hook 是不是
# 我们装的"必须同时认新旧两个标记：只认新的话，老项目重跑 install-hooks 会把自家
# hook 当成别人的备份一份，看着像撞车；写入一律用新 MARK。
LEGACY_MARK="# managed-by: install-hooks.sh (eng-doc-system)"
HOOKS="pre-commit pre-push"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "✗ 当前目录不是 git 仓库：$(pwd)" >&2
  echo "  先 git init，或在项目根目录运行。" >&2
  exit 1
fi
if [ ! -f "$SRC" ]; then
  echo "✗ 找不到门禁脚本：$SRC" >&2
  exit 1
fi

MODE="install"
case "${1:-}" in
  --check)  MODE="check" ;;
  --remove) MODE="remove" ;;
  ""|-h|--help)
    [ "${1:-}" = "" ] || { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }
    ;;
  *) echo "✗ 未知参数：$1（支持 --check / --remove）" >&2; exit 2 ;;
esac

is_ours() {
  [ -f "$1" ] || return 1
  grep -qF "$MARK" "$1" 2>/dev/null && return 0
  grep -qF "$LEGACY_MARK" "$1" 2>/dev/null && return 0
  return 1
}

rc=0
for h in $HOOKS; do
  dst="${HOOKS_DIR}/${h}"

  if [ "$MODE" = "check" ]; then
    if is_ours "$dst"; then
      printf '  ✓ %-11s 已安装（本脚本管理）\n' "$h"
    elif [ -f "$dst" ]; then
      printf '  ! %-11s 存在但不是本脚本安装的，装的时候会先备份\n' "$h"
    else
      printf '  - %-11s 未安装\n' "$h"; rc=1
    fi
    continue
  fi

  if [ "$MODE" = "remove" ]; then
    if is_ours "$dst"; then
      rm -f "$dst" && printf '  - 已卸载 %s\n' "$h"
    else
      printf '  - 跳过 %s（不是本脚本安装的，不动）\n' "$h"
    fi
    continue
  fi

  mkdir -p "$HOOKS_DIR"
  if [ -f "$dst" ] && ! is_ours "$dst"; then
    bak="${dst}.bak.$(date +%Y%m%d%H%M%S)"
    cp -p "$dst" "$bak"
    printf '  ! %s 已存在且不是本脚本安装的，已备份到 %s\n' "$h" "$(basename "$bak")"
  fi
  {
    printf '#!/usr/bin/env bash\n'
    printf '%s\n' "$MARK"
    printf '# 真实逻辑在 scripts/githook-gate.sh——升级骨架时自动跟着升级。\n'
    printf 'exec bash "$(git rev-parse --show-toplevel)/scripts/githook-gate.sh" %s "$@"\n' "$h"
  } > "$dst"
  chmod +x "$dst"
  printf '  + 已安装 %s\n' "$h"
done

if [ "$MODE" = "install" ]; then
  echo
  echo "门禁已生效。现在在 main 上直接提交会被拒绝（见 AGENTS.md §8.3）。"
  echo "自检：./scripts/install-hooks.sh --check"
fi
exit $rc
