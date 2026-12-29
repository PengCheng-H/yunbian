#!/usr/bin/env bash
# 安装/更新本仓库的 skill 到目标 AI 助手的 skill 目录。
#
# 用法：
#   ./scripts/install.sh <skill-name|all>                       # 默认装到用户级 ~/.workbuddy/skills
#   ./scripts/install.sh <skill-name|all> --host <宿主>          # 装到指定宿主的用户级目录
#   ./scripts/install.sh <skill-name|all> --project <路径>       # 装到 <项目>/<宿主目录>
#   ./scripts/install.sh <skill-name|all> --host all --project <路径>  # 一次装到全部宿主
#   ./scripts/install.sh --list-hosts                           # 列出支持的宿主与落点
#
# 宿主：workbuddy（默认，向后兼容）| claude | codex | cursor | gemini | copilot | windsurf | trae | agents | all
#
# 注意 trae：用户级按本机版本自动探测——存在 ~/.trae-cn 时落到 ~/.trae-cn/skills
# （国内版优先），否则 ~/.trae/skills。项目级两家同为 <项目>/.trae/skills。
#
# 行为：覆盖目标 skill 目录内同名文件（--delete 清掉已删除的旧模板），不碰其他 skill。
# 不装 CHANGELOG.md：那是仓库真源，装着只会占宿主上下文（eng-workflow 一份 92KB），
# 变更记录看仓库/Release。
# 元数据：装完在目标目录写 .install.json（来源仓库/commit/版本/时间），供 skill_selfcheck.sh 比对。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

TARGET="all"
TARGET_SEEN=0
PROJECT=""
HOST="workbuddy"
HOST_SEEN=0

# 支持的宿主。`all` 不在此列：它是展开成下面全部宿主的语法糖。
# 目录路径按各家官方文档取舍：项目级优先用该工具自己的约定目录，
# 没有项目级约定的（copilot/windsurf）退化为其默认 rules 目录所在的父级。
#
# `.agents/skills`（宿主名 agents）是多方共享的通用路径，Codex / Cursor /
# Gemini CLI / GitHub Copilot 官方都读它。详见 docs/跨工具适配矩阵.md。
ALL_HOSTS="workbuddy claude codex cursor gemini copilot windsurf trae"

host_ok() {
  case "$1" in
    workbuddy|claude|codex|cursor|gemini|copilot|windsurf|trae|agents|all) return 0 ;;
    *) return 1 ;;
  esac
}

# 解析某宿主在某作用域下的 skill 根目录。
# $1=host，$2=项目路径（空串表示用户级）
dest_root() {
  local host="$1" proj="$2" base
  if [ -n "$proj" ]; then base="$proj"; else base="${HOME}"; fi
  case "$host" in
    workbuddy) printf '%s/.workbuddy/skills\n' "$base" ;;
    claude)    printf '%s/.claude/skills\n' "$base" ;;
    # Codex 官方只扫描 .agents/skills（仓库 $CWD / 上级 / 仓库根三级）与
    # ~/.agents/skills（用户级）、/etc/codex/skills（管理员级）。
    # 它**不读** `.codex/skills`——早先版本按目录名想当然映射到那里，
    # 结果 skill 装进去不生效且无任何报错。此处已改正。
    codex)     printf '%s/.agents/skills\n' "$base" ;;
    # 通用共享路径：Codex / Cursor / Gemini CLI / Copilot 都读。
    # 只装一份即可服务四家，避免 --host all 铺 4 份重复副本。
    agents)    printf '%s/.agents/skills\n' "$base" ;;
    cursor)    printf '%s/.cursor/skills\n' "$base" ;;
    gemini)    printf '%s/.gemini/skills\n' "$base" ;;
    # GitHub Copilot 项目级读 .github/skills，用户级读 ~/.copilot/skills
    copilot)
      if [ -n "$proj" ]; then printf '%s/.github/skills\n' "$proj"
      else printf '%s/.copilot/skills\n' "${HOME}"; fi ;;
    # Windsurf 项目级读 .windsurf/skills，用户级在 Codeium 数据目录下
    windsurf)
      if [ -n "$proj" ]; then printf '%s/.windsurf/skills\n' "$proj"
      else printf '%s/.codeium/windsurf/skills\n' "${HOME}"; fi ;;
    # Trae 项目级读 .trae/skills（国际版与国内版**同路径**，无歧义，所以项目级
    # 不做任何探测）。用户级两家分家：国际版 ~/.trae，国内版 ~/.trae-cn。
    #
    # 早先这里写死 ~/.trae/skills，在只装了国内版的机器上会**静默装到无人读的
    # 目录**——命令 rc=0、输出"installed"，但 IDE 永远看不到。这是本仓库自己
    # 的实测文档 docs/8家实测清单.md 第四节记录的真问题，故改为按实探测。
    trae)
      if [ -n "$proj" ]; then
        printf '%s/.trae/skills\n' "$proj"
      elif [ -d "${HOME}/.trae-cn" ]; then
        # 国内版优先：本机若同时存在两版，CN 是实际在用的那个（trae 命令即 trae-cn）。
        printf '%s/.trae-cn/skills\n' "${HOME}"
      else
        printf '%s/.trae/skills\n' "${HOME}"
      fi ;;
  esac
}

list_hosts() {
  local h
  for h in $ALL_HOSTS; do
    printf '  %-10s 用户级 %s\n' "$h" "$(dest_root "$h" "")"
    printf '  %-10s 项目级 %s\n' "" "$(dest_root "$h" "<项目>")"
  done
  printf '  %-10s 装到以上全部宿主\n' "all"
  printf '\n'
  printf '  %-10s 用户级 %s\n' "agents" "$(dest_root agents "")"
  printf '  %-10s 项目级 %s\n' "" "$(dest_root agents "<项目>")"
  printf '  %-10s 通用共享路径（不在 all 内）：Codex / Cursor / Gemini CLI / Copilot 都读。\n' ""
  printf '  %-10s 只装一份即服务这四家；codex 已指向同一目录，另装 agents 会重复。\n' ""
  # Trae 用户级按版本探测：把「为什么落这里」摆到用户面前，避免装完不知所踪。
  if [ -d "${HOME}/.trae-cn" ]; then
    printf '\n'
    printf '  注：检测到 ~/.trae-cn（Trae 国内版），trae 用户级落到 ~/.trae-cn/skills。\n'
    printf '      Trae 国际版用户级是 ~/.trae/skills；项目级两家同为 <项目>/.trae/skills。\n'
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | sed '$d' | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --list-hosts)
      list_hosts
      exit 0
      ;;
    --host)
      [ $# -ge 2 ] || { echo "error: --host 需要一个宿主名（可用: $ALL_HOSTS all）" >&2; exit 2; }
      case "$2" in
        '') { echo "error: --host 不能为空（可用: $ALL_HOSTS all）" >&2; exit 2; } ;;
      esac
      host_ok "$2" || { echo "error: 未知宿主 $2（可用: $ALL_HOSTS all）" >&2; exit 2; }
      HOST="$2"; HOST_SEEN=1; shift 2 ;;
    --project)
      [ $# -ge 2 ] || { echo "error: --project 需要一个非空路径" >&2; exit 2; }
      case "$2" in
        '') { echo "error: --project 需要一个非空路径" >&2; exit 2; } ;;
        *[![:space:]]*) ;;
        *) { echo "error: --project 路径不能全是空白" >&2; exit 2; } ;;
      esac
      PROJECT="$2"; shift 2 ;;
    -*) { echo "error: 未知参数 $1" >&2; exit 2; } ;;
    *)
      [ "$TARGET_SEEN" -eq 0 ] || { echo "error: 只能指定一个 skill 名" >&2; exit 2; }
      TARGET="$1"; TARGET_SEEN=1; shift ;;
  esac
done

# 空参数必须在**动文件系统之前**拦下，退货用码 2（用法错误）。
# `--project ""` 此前被当成「没给 --project」，静默装到全局 ~/.workbuddy/skills ——
# 用户以为装进项目，实际污染了用户级目录，且 rc=0 看起来一切正常。
# PROJECT 的空值是合法的「未传 --project」（装到用户级），显式空值已在解析阶段拦下，
# 这里不能再按空值拒绝一次，否则正常安装会被误杀。
case "$TARGET" in
  '') { echo "error: skill 名不能为空" >&2; exit 2; } ;;
  *[![:space:]]*) ;;
  *) { echo "error: skill 名不能全是空白" >&2; exit 2; } ;;
esac

if [ -n "$PROJECT" ]; then
  # 允许目标项目尚未创建：自动建目录（方便给新项目预装 skill）
  mkdir -p "$PROJECT"
fi

# 展开 `all`：显式列出而非遍历变量，避免顺序或拼写漂移。
if [ "$HOST" = "all" ]; then
  HOSTS="$ALL_HOSTS"
else
  HOSTS="$HOST"
fi

# 落安装元数据：副本与仓库的唯一联系。缺了它，skill 永远不知道自己落后。
# 多宿主安装时额外记 host，便于事后分辨这个副本是给谁装的。
write_meta() {
  local dst="$1" name="$2" ver="$3" commit="$4" remote="$5" host="$6"
  if ! command -v python3 >/dev/null 2>&1; then
    echo "  ! 未找到 python3，跳过 .install.json（版本自检将不可用）"
    return 0
  fi
  EDS_REPO="$REPO_ROOT" python3 - "$dst" "$name" "$ver" "$commit" "$remote" "$host" <<'PY'
import datetime, json, os, sys
dst, name, ver, commit, remote, host = sys.argv[1:7]
meta = {
    "skill": name,
    "version": ver,
    "commit": commit,
    "remote": remote,
    "host": host,
    "repo": os.path.realpath(os.environ.get("EDS_REPO", "")),
    "installed_at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
}
p = os.path.join(dst, ".install.json")
with open(p, "w", encoding="utf-8") as f:
    json.dump(meta, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY
}

install_one() {
  local name="$1" host="$2"
  local src="$SKILLS_DIR/$name"
  if [ ! -d "$src" ]; then
    # 必须 ${name}：全角括号紧邻变量名时会被 bash 吞进标识符，set -u 下报
    # unbound variable，真正的错误信息反而打不出来（实测 rc 从 2 变成 1）。
    echo "error: skill 不存在: ${name}（可用: $(ls -1 "$SKILLS_DIR" 2>/dev/null | tr '\n' ' ')）" >&2
    exit 2
  fi
  if [ ! -f "$src/SKILL.md" ]; then
    echo "error: $name 缺少 SKILL.md，不是合法 skill" >&2
    exit 2
  fi

  # 变量名不要与 dest_root 函数同名：bash 虽分属两个命名空间，但读代码的人会困惑。
  local droot dst
  droot="$(dest_root "$host" "$PROJECT")"
  dst="$droot/$name"
  mkdir -p "$droot"

  if command -v rsync >/dev/null 2>&1; then
    # 不删 .install.json：它在目标侧生成，源里没有；先保留，稍后重写
    # 不装 CHANGELOG.md：仓库真源，不进安装副本
    rsync -a --delete --exclude='.DS_Store' --exclude='.install.json' --exclude='__pycache__' \
      --exclude='CHANGELOG.md' "$src/" "$dst/"
    # rsync 的 --exclude 同时保护接收端同名文件不被 --delete 删掉（exclude 只作用于
    # 接收端过滤），所以已装副本里那份旧 CHANGELOG.md 会一直留着——必须显式删。
    rm -f "$dst/CHANGELOG.md" 2>/dev/null || true
  else
    # 无 rsync 时退化为复制（不删除旧文件）
    mkdir -p "$dst"
    cp -R "$src/." "$dst/"
    find "$dst" -name '.DS_Store' -delete 2>/dev/null || true
    rm -rf "$dst/scripts/__pycache__" 2>/dev/null || true
    # 退化路径不删旧文件：不主动清掉，已装副本里那份旧 CHANGELOG.md 会永远留着
    rm -f "$dst/CHANGELOG.md" 2>/dev/null || true
  fi

  local ver="?" commit="" remote=""
  # 同样写成 if 而不是 `[ -f ... ] && ver=...`：它虽然在函数中间、后面还有命令
  # 会覆盖退出码，但同一函数里留两种风格，下次重构挪动顺序就会复发上面那个 bug。
  # 本仓库的纪律是：只要 `&&` 的左侧可能为假，就写成 if。
  if [ -f "$src/VERSION" ]; then ver="$(tr -d '[:space:]' < "$src/VERSION")"; fi
  if git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    commit="$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null || true)"
    remote="$(git -C "$REPO_ROOT" remote get-url origin 2>/dev/null || true)"
  fi
  write_meta "$dst" "$name" "$ver" "$commit" "$remote" "$host"

  echo "installed: $name@$ver -> $dst  [host=$host]"
  # ⚠ 这里必须写成 if 语句，不能写成 `[ -n "$commit" ] && echo ...`。
  #   `a && b` 是**列表**，它的退出码是最后一个执行项的状态：commit 为空时
  #   `[ -n "" ]` 返回 1，整个列表返回 1，而它恰是 install_one 的最后一条命令，
  #   于是**函数返回 1，install.sh 退出码 1**——文件其实已经装好了。
  #   这个 bug 在 git 仓库内永远不显形（本机测 install.sh 一直是 rc=0），
  #   因为那里 commit 非空；只有「无 .git 的快照目录」才触发，也就是
  #   install-remote.sh 解压出来的那个临时目录——**首装场景 100% 命中**。
  #   它是被 install-remote.sh 的 `|| die 1 "安装脚本执行失败"` 兜出来的：
  #   前者看到 rc=1 就报失败，而用户此刻文件其实已经到位，会以为装坏了。
  if [ -n "$commit" ]; then
    echo "  来源: ${REPO_ROOT} @ $(git -C "$REPO_ROOT" rev-parse --short "$commit")"
  fi
}

if [ "$TARGET" = "all" ]; then
  found=0
  for d in "$SKILLS_DIR"/*/; do
    [ -d "$d" ] || continue
    for h in $HOSTS; do
      install_one "$(basename "$d")" "$h"
    done
    found=1
  done
  [ "$found" = "1" ] || { echo "error: $SKILLS_DIR 下没有 skill" >&2; exit 2; }
else
  for h in $HOSTS; do
    install_one "$TARGET" "$h"
  done
fi

echo ""
if [ "$HOST" = "all" ]; then
  echo "提示：已装到全部宿主。各家识别时机不同（多数需新开会话，Claude Code / Gemini CLI 可用 /skills 确认）。"
  echo "      其中 .agents/skills 一份同时服务 Codex / Cursor / Gemini CLI / Copilot；"
  echo "      若只想装这一份共享副本，用 --host agents。"
else
  echo "提示：新装的 skill 可能需要新开一个会话才会被 AI 助手识别。"
fi