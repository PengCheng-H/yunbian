#!/usr/bin/env bash
# 本机一键同步：git pull 之后，把仓库里的 skill 同时刷进**多个本机宿主**的用户级目录，
# 并打印各副本版本，方便一眼确认哪家落后。
#
# 为什么需要它：install.sh 一次只装一个宿主，多宿主就得记两条命令并**都别忘**。
# 忘了其中一个，那家的副本会静默停在旧版本（skill 加载只读本地，不查版本）。
#
# 用法：
#   ./scripts/sync-local.sh                     # 同步默认宿主组合
#   ./scripts/sync-local.sh --hosts workbuddy,trae   # 指定宿主（逗号分隔）
#   ./scripts/sync-local.sh --dry-run           # 只打印将要做的事与各宿主落点
#   ./scripts/sync-local.sh --no-pull           # 跳过 git pull（仓库已是最新时用）
#
# 默认宿主组合：workbuddy + trae（本机实际在用的两个）。其余宿主显式指定即可，
# 刻意不默认 --host all——那会在 Cursor / Gemini / Copilot 等目录铺一堆用不到的副本。
#
# 不做什么：不 git pull 之外的任何仓库变更、不 commit、不 push、不删任何 skill。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$REPO_ROOT/scripts/install.sh"

HOSTS="workbuddy,trae"
DRY_RUN=0
DO_PULL=1
TARGETS="all"

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | sed '$d' | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --hosts)
      [ $# -ge 2 ] || { echo "error: --hosts 需要逗号分隔的宿主名" >&2; exit 2; }
      case "$2" in
        '') { echo "error: --hosts 不能为空" >&2; exit 2; } ;;
      esac
      # 干掉空白，允许 "workbuddy, trae" 这种写法
      HOSTS="$(printf '%s' "$2" | tr -d '[:space:]')"
      shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --no-pull) DO_PULL=0; shift ;;
    -*) { echo "error: 未知参数 $1" >&2; exit 2; } ;;
    *)  [ "$TARGETS" = "all" ] || { echo "error: 只能指定一个 skill 名" >&2; exit 2; }
        TARGETS="$1"; shift ;;
  esac
done

[ -x "$INSTALL" ] || { echo "error: 找不到可执行的 $INSTALL" >&2; exit 2; }

echo "== 仓库 =="
echo "  路径: $REPO_ROOT"

# 拉取放到**装之前**：先装再拉会把旧版本刷一遍，白做工。
if [ "$DO_PULL" = "1" ]; then
  if git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    if [ "$DRY_RUN" = "1" ]; then
      echo "  (dry-run) 将执行: git pull --ff-only"
    else
      # --ff-only：本机仓库有本地提交分叉时**停下报错**，而不是悄悄造一个 merge commit。
      # 同步脚本不该替用户做合并决策。
      echo "  拉取上游…"
      if ! git -C "$REPO_ROOT" pull --ff-only 2>&1 | sed 's/^/    /'; then
        echo "" >&2
        echo "! git pull 失败（可能本地有分叉提交）。未安装任何文件。" >&2
        echo "  先处理 git 状态，或用 --no-pull 只装当前内容。" >&2
        exit 1
      fi
    fi
  else
    echo "  跳过 pull：不是 git 仓库"
  fi
else
  echo "  跳过 pull：--no-pull"
fi

echo ""
echo "== 目标宿主 =="
# 把逗号串转成空格串供 for 循环用
HOST_LIST="$(printf '%s' "$HOSTS" | tr ',' ' ')"
for h in $HOST_LIST; do
  # 借用 install.sh 的落点解析，保证两边永远一致，不在这里复述一遍路径规则
  dst="$("$INSTALL" --list-hosts 2>/dev/null | awk -v h="$h" '$1==h {print $3}' | head -1)"
  [ -n "$dst" ] || dst="?"
  echo "  $h -> $dst"
done

if [ "$DRY_RUN" = "1" ]; then
  echo ""
  echo "(dry-run) 将安装: $TARGETS  到上述宿主。未改动任何文件。"
  exit 0
fi

echo ""
echo "== 安装 =="
for h in $HOST_LIST; do
  bash "$INSTALL" "$TARGETS" --host "$h" || { echo "! $h 安装失败" >&2; exit 1; }
done

echo ""
echo "== 版本核对 =="
# 读副本自己的 VERSION 与 .install.json，两者不一致说明装了但元数据没写成功。
fail=0
for h in $HOST_LIST; do
  dst="$("$INSTALL" --list-hosts 2>/dev/null | awk -v h="$h" '$1==h {print $3}' | head -1)"
  [ -n "$dst" ] || continue
  for d in "$dst"/*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    v="$(tr -d '[:space:]' < "$d/VERSION" 2>/dev/null || echo '?')"
    meta_v=""
    if [ -f "$d/.install.json" ]; then
      meta_v="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("version",""))' "$d/.install.json" 2>/dev/null || true)"
    fi
    if [ -z "$meta_v" ]; then
      printf '  %-10s %-16s %-8s  ! 缺 .install.json\n' "$h" "$name" "$v"
      fail=1
    elif [ "$meta_v" != "$v" ]; then
      printf '  %-10s %-16s %-8s  ! 元数据记 %s\n' "$h" "$name" "$v" "$meta_v"
      fail=1
    else
      printf '  %-10s %-16s %-8s  ok\n' "$h" "$name" "$v"
    fi
  done
done

echo ""
if [ "$fail" = "1" ]; then
  echo "! 有副本版本或元数据异常，见上。"
  exit 1
fi
echo "同步完成。新装的 skill 通常需要新开会话才会被识别。"