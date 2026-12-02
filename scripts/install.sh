#!/usr/bin/env bash
# 安装/更新本仓库的 skill 到 WorkBuddy skill 目录。
#
# 用法：
#   ./scripts/install.sh <skill-name|all>             # 装到用户级 ~/.workbuddy/skills
#   ./scripts/install.sh <skill-name|all> --project <路径>   # 装到 <项目>/.workbuddy/skills
#
# 行为：覆盖目标 skill 目录内同名文件（--delete 清掉已删除的旧模板），不碰其他 skill。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

TARGET="all"
PROJECT=""

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --project)
      [ $# -ge 2 ] || { echo "error: --project 需要一个路径" >&2; exit 2; }
      PROJECT="$2"; shift 2 ;;
    *)
      TARGET="$1"; shift ;;
  esac
done

if [ -n "$PROJECT" ]; then
  # 允许目标项目尚未创建：自动建目录（方便给新项目预装 skill）
  mkdir -p "$PROJECT"
  DEST_ROOT="$PROJECT/.workbuddy/skills"
else
  DEST_ROOT="${HOME}/.workbuddy/skills"
fi

install_one() {
  local name="$1"
  local src="$SKILLS_DIR/$name"
  if [ ! -d "$src" ]; then
    echo "error: skill 不存在: $name（可用: $(ls -1 "$SKILLS_DIR" 2>/dev/null | tr '\n' ' '))" >&2
    exit 2
  fi
  if [ ! -f "$src/SKILL.md" ]; then
    echo "error: $name 缺少 SKILL.md，不是合法 skill" >&2
    exit 2
  fi

  local dst="$DEST_ROOT/$name"
  mkdir -p "$DEST_ROOT"

  if command -v rsync >/dev/null 2>&1; then
    rsync -a --delete --exclude='.DS_Store' "$src/" "$dst/"
  else
    # 无 rsync 时退化为复制（不删除旧文件）
    mkdir -p "$dst"
    cp -R "$src/." "$dst/"
    find "$dst" -name '.DS_Store' -delete 2>/dev/null || true
  fi

  local ver="?"
  [ -f "$src/VERSION" ] && ver="$(tr -d '[:space:]' < "$src/VERSION")"
  echo "installed: $name@$ver -> $dst"
}

if [ "$TARGET" = "all" ]; then
  found=0
  for d in "$SKILLS_DIR"/*/; do
    [ -d "$d" ] || continue
    install_one "$(basename "$d")"
    found=1
  done
  [ "$found" = "1" ] || { echo "error: $SKILLS_DIR 下没有 skill" >&2; exit 2; }
else
  install_one "$TARGET"
fi

echo ""
echo "提示：新装的 skill 可能需要新开一个会话才会被 AI 助手识别。"
