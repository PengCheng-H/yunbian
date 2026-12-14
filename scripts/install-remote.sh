#!/usr/bin/env bash
# 远端一键安装：**不用先 clone 仓库**，直接从 GitHub 取快照装进宿主的 skills 目录。
#
# 为什么要有它（而不是只写进 README 让人 clone）：
#   install.sh 是给「已经站在仓库里」的人用的（它靠 BASH_SOURCE 定位 skills/）。
#   市场、群聊、文章里点进来的人没有仓库，让他先 clone 再 cd 再跑——这一步就流失了
#   大部分人。本脚本把「取代码」和「装代码」合成一条命令，是本仓库安装漏斗的最前端。
#
# 用法：
#   curl -fsSL https://raw.githubusercontent.com/PengCheng-H/yunbian/main/scripts/install-remote.sh | bash
#   curl -fsSL .../install-remote.sh | bash -s -- --host claude
#   curl -fsSL .../install-remote.sh | bash -s -- --skill release-ops --host claude
#   ./scripts/install-remote.sh --skill release-ops --dry-run     # 仓库内本地跑也行
#
# 参数：
#   --skill <name|all>   装哪一个（默认 all）
#   --host <宿主>         同 install.sh，默认 workbuddy；可给 all
#   --ref <分支|tag>      取哪一版（默认 main；企业内网可指定 tag 锁版本）
#   --repo <owner/repo>   换来源仓库（默认 PengCheng-H/yunbian；fork 后自测用）
#   --project <路径>      装到项目级而非用户级
#   --no-verify          跳过 SKILL.md 存在性复核（不建议）
#   --dry-run            只打印将发生什么，不写文件
#   -h | --help
#
# 退出码：0 成功／1 运行失败（下载、解压、结构复核）／2 参数错误／3 缺依赖。
#
# **三条坑，都实测踩过，写在这里免得下次重构时踩回去**：
#   ① `unzip -d <dir>` 在 dir **不存在**时直接报错退出（rc=2），不会自动建目录。
#      而 `curl | bash` 首装场景下目标目录几乎必然不存在。所以必须先 `mkdir -p`。
#      zip 内的顶层目录是 `.claude/` `.workbuddy/` 等，解压目标是 **HOME**（或项目根），
#      不是 skills 目录——解到 skills 目录里会变成 `skills/.claude/skills/...`。
#   ② 管道里 `bash` 的 stdin 是脚本内容本身，任何 `read` / `curl` 若没重定向 stdin
#      都会把它吃掉，表现为「脚本莫名在中间截断」。这里每处子命令都显式 `< /dev/null`。
#   ③ 不用 `set -e` 收尾：末尾要按自己的错误码区分 1/3，`-e` 会把它们压成 1。
#      `-u` 和 `pipefail` 仍开着。
set -uo pipefail

REPO_SLUG="PengCheng-H/yunbian"
REF="main"
HOST="workbuddy"
SKILL="all"
PROJECT=""
DRY=0
VERIFY=1

HOSTS_ALL="workbuddy claude codex cursor gemini copilot windsurf trae"

usage() { awk 'NR>1 && /^#/ {sub(/^# ?/, ""); print; next} NR>1 {exit}' "${BASH_SOURCE[0]}"; }

die() { printf 'error: %s\n' "$2" >&2; exit "$1"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --skill)   [ $# -ge 2 ] || die 2 "--skill 需要参数"; SKILL="$2"; shift 2 ;;
    --host)    [ $# -ge 2 ] || die 2 "--host 需要参数"; HOST="$2"; shift 2 ;;
    --ref)     [ $# -ge 2 ] || die 2 "--ref 需要参数"; REF="$2"; shift 2 ;;
    --repo)    [ $# -ge 2 ] || die 2 "--repo 需要参数"; REPO_SLUG="$2"; shift 2 ;;
    --project) [ $# -ge 2 ] || die 2 "--project 需要参数"; PROJECT="$2"; shift 2 ;;
    --no-verify) VERIFY=0; shift ;;
    --dry-run) DRY=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die 2 "未知参数 $1（见 --help）" ;;
  esac
done

# 参数校验一律前移：`curl | bash` 场景下用户看不到半截进度，错了要么早说要么别提。
case "$SKILL" in ''|*[![:space:]]*) [ -n "$SKILL" ] || die 2 "skill 名不能为空" ;; *) die 2 "skill 名不能全是空白" ;; esac

# ⚠ 每个变量都要写成 ${HOST}，不能写 "$HOST"。
#   踩过两次（本仓库 CHANGELOG 记过 8 次同型）：全角括号「（」紧跟变量名时，
#   bash 会把括号的首字节当成变量名的一部分，于是 `$HOST（` 被解析成
#   `${HOST（}` → set -u 下 "HOST（: unbound variable"，rc 从 2 变 1，
#   而且**真正的错误信息一个字都打不出来**——用户只看到 unbound variable。
#   症状在中文报错里几乎是默认会发生：只要变量后面直接跟中文标点，就得加花括号。
case " $HOSTS_ALL all " in *" ${HOST} "*) ;; *) die 2 "未知宿主 ${HOST}（可用: ${HOSTS_ALL} all）" ;; esac
case "$REF" in *[![:alnum:]./_-]*) die 2 "--ref 含可疑字符: ${REF}" ;; esac

need() { command -v "$1" >/dev/null 2>&1; }
for c in curl python3; do
  need "$c" || die 3 "缺少依赖 ${c}（macOS 与主流 Linux 均自带；精简镜像需先安装）"
done
# unzip 刻意**不是**依赖：解压走 python3 zipfile，见第 3 节的长注释。
# 早先这里把 unzip 列成硬依赖，而它恰是会解坏中文文件名的那一个——
# 依赖着一个正在坏事的工具，比不用它更危险。

WORK="$(mktemp -d "${TMPDIR:-/tmp}/yunbian-install.XXXXXX")"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT INT TERM

BASE="https://raw.githubusercontent.com/$REPO_SLUG/$REF"
ZIP="$WORK/src.zip"

say() { printf '%s\n' "$*"; }

say "芸编 skill 远端安装"
say "  来源  $REPO_SLUG @ $REF"
say "  目标  skill=$SKILL  host=$HOST${PROJECT:+  project=$PROJECT}"
[ "$DRY" = "1" ] && say "  模式  dry-run（不写任何文件）"
say ""

# --- 1. 取版本号（只为把「装的是哪一版」印给用户）-------------------------
# 版本号真源是 CHANGELOG 里第一条 `## [repo-vX.Y.Z]`。仓库没有单独的 VERSION 文件
# （skill 各自有，仓库级用 tag + CHANGELOG 条目表达），所以只能从 CHANGELOG 首条取。
#
# ⚠ 这里踩过一次：早先写的是「先试 skills/.repo-version，再 grep README」。
#   skills/.repo-version 从来不存在；README 里的 repo-v 是**举例**（repo-v1.1.4、
#   repo-v1.1.17），grep 出来是个陈旧假版本——用户会以为装的是老版。
#   教训与仓库里其它抽段事故同型：**取错源比取不到更糟**，因为不报错。
# 远端取不到时宁可不打印版本，也不猜。
VERSION=""
CHANGELOG_TMP="$WORK/changelog.md"
# ⚠ 必须有 --max-time：实测 raw.githubusercontent.com 在部分网络下会**连上但不返回**
#   （20s 超时、0 字节）。无超时会让首屏卡到用户以为脚本死了——`curl | bash` 场景下
#   用户无法 Ctrl-C 只杀某一环，只能整条掐掉，表现为「一条命令执行完什么都没发生」。
#   版本号只是锦上添花，**超时就必须放弃**，不能拿它赌主流程的响应性。
if curl -fsSL --max-time 12 --max-filesize 4000000 "$BASE/CHANGELOG.md" -o "$CHANGELOG_TMP" </dev/null 2>/dev/null; then
  # 只认段标题形态 `## [repo-vX.Y.Z]`，不全文 grep：正文里大量历史版本号。
  VERSION="$(grep -oE '^## \[repo-v[0-9]+\.[0-9]+\.[0-9]+\]' "$CHANGELOG_TMP" | head -1 | tr -d '[]# ')"
fi
say "  版本  ${VERSION:-（未能读取，继续安装）}"

# --- 2. 下载 zip 快照 -----------------------------------------------------
# 用 /archive/refs/<ref>.zip 而不是 git clone：clone 要完整历史（本仓库数百 KB～数 MB），
# zip 只要快照；且首装场景下 git 可能没装（部分精简镜像），curl+unzip 更稳。
say ""
say "→ 下载 zip 快照"
# URL 里 ref 若含 `/`（如 feature/x），archive 接口要求路径原样，不加编码。
ZIP_URL="https://github.com/$REPO_SLUG/archive/refs/heads/$REF.zip"
# tag 走另一个前缀；先试分支，404 再试 tag。两处都失败才报错——
# 不猜用户给的是分支还是 tag，靠 HTTP 事实判断。
#
# 超时给 120s：仓库快照实测 ~760K，慢网下也在秒级；给足余量是为了不误杀，
# 但必须有——没有超时的下载在弱网下会无限挂起，用户只会以为命令坏了。
if ! curl -fsSL --max-time 120 "$ZIP_URL" -o "$ZIP" </dev/null 2>"$WORK/dl.err"; then
  ZIP_URL="https://github.com/$REPO_SLUG/archive/refs/tags/$REF.zip"
  curl -fsSL --max-time 120 "$ZIP_URL" -o "$ZIP" </dev/null 2>"$WORK/dl.err" \
    || die 1 "下载失败：$REPO_SLUG@$REF 既不是分支也不是 tag（$(head -1 "$WORK/dl.err")）"
fi
say "  ✓ $(du -h "$ZIP" | cut -f1)  $ZIP_URL"

# --- 3. 解压到临时目录，先把结构认清楚再动 HOME ---------------------------
say ""
say "→ 解压并复核结构"
#
# ⚠ 这里**不能用 unzip**，实测踩过（2026-12-14，macOS 自带 UnZip 6.00）：
#   GitHub 的 archive zip 里，38 个中文文件名条目带了 UTF-8 标志位（flags=0x800），
#   其余是 ASCII。Info-ZIP 6.00 遇到这组合会把中文名按本地编码二次解释，
#   结果是**解到一半报 "write error (disk full?)" 后交互式追问 y/n，
#   且在 `curl | bash` 场景下 stdin 不是终端——它直接放弃，rc=50，
#   而 skills/ 目录根本没解出来**。非静默模式下更糟：它把 `Continue? (y/n)` 打进
#   输出流，看起来像脚本卡死。
#   Python 的 zipfile 按标志位正确解码（实测 266 条目全解），且是标准库、无外部依赖。
#   所以解压统一交给 python3——这也是本脚本开头把 python3 列为硬依赖的原因。
python3 - "$ZIP" "$WORK/x" <<'PY' || die 1 "解压失败（zip 可能损坏，或磁盘空间不足）"
import os, sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
with zipfile.ZipFile(src) as z:
    bad = z.testzip()
    if bad is not None:
        sys.exit(f"  zip 内 {bad} 校验失败，下载可能被截断")
    z.extractall(dst)
PY
# GitHub archive 的顶层目录名带 ref（yunbian-main / yunbian-repo-v1.1.54），
# 不能写死；取唯一那一层。
TOP="$(find "$WORK/x" -mindepth 1 -maxdepth 1 -type d | head -1)"
[ -n "$TOP" ] || die 1 "解压后没有顶级目录，zip 结构异常"
[ -d "$TOP/skills" ] || die 1 "快照里没有 skills/ 目录，来源仓库不对（--repo 指错了？）"

# skill 名校验：必须在快照里真实存在，且带 SKILL.md。
# 这一步放在写 HOME 之前，是为了让「名字打错」永远不产生半个安装结果。
if [ "$SKILL" != "all" ]; then
  [ -d "$TOP/skills/$SKILL" ] || die 2 "skill 不存在: ${SKILL}（可用: $(ls -1 "$TOP/skills" | tr '\n' ' ')）"
  [ -f "$TOP/skills/$SKILL/SKILL.md" ] || die 1 "$SKILL 缺 SKILL.md，不是合法 skill"
fi

# --- 4. 按宿主搬文件 -----------------------------------------------------
# 复用 install.sh 的副本，而不是在这里重写一份路径映射。
# 理由：宿主落点表（尤其 trae 的 .trae-cn 探测、codex 只读 .agents/skills）
# 是踩过坑才对的，两处各写一份必然漂移。install.sh 就在快照里，直接调它。
INSTALLER="$TOP/scripts/install.sh"
[ -f "$INSTALLER" ] || die 1 "快照里缺 scripts/install.sh，无法安装"

if [ "$DRY" = "1" ]; then
  say ""
  say "（dry-run）将执行："
  say "  bash $INSTALLER $SKILL --host $HOST${PROJECT:+ --project $PROJECT}"
  say "落点预览："
  bash "$INSTALLER" --list-hosts </dev/null | grep -E "^  ($HOST|$HOSTS_ALL) " || true
  exit 0
fi

say ""
say "→ 安装到宿主"
# --project 已由本脚本校验过非空；这里只在真有值时传，避免空串被 install.sh 当成
# 「用户级」而静默降级（install.sh 会拦空串，但那是它的事，本节不制造这个输入）。
if [ -n "$PROJECT" ]; then
  mkdir -p "$PROJECT" || die 1 "无法创建项目目录 $PROJECT"
  bash "$INSTALLER" "$SKILL" --host "$HOST" --project "$PROJECT" </dev/null || die 1 "安装脚本执行失败"
else
  bash "$INSTALLER" "$SKILL" --host "$HOST" </dev/null || die 1 "安装脚本执行失败"
fi

# --- 5. 复核：装完要能读回来 -------------------------------------------
# 「命令 rc=0 但宿主看不到」是本仓库踩过的真坑（trae 落点写死那次）。
# 所以装完不靠 install.sh 的自信，自己再数一遍 SKILL.md。
if [ "$VERIFY" = "1" ]; then
  say ""
  say "→ 复核"
  BASE_DIR="${PROJECT:-$HOME}"
  case "$HOST" in
    workbuddy) ROOTS="$BASE_DIR/.workbuddy/skills" ;;
    claude)    ROOTS="$BASE_DIR/.claude/skills" ;;
    codex)     ROOTS="$BASE_DIR/.agents/skills" ;;
    cursor)    ROOTS="$BASE_DIR/.cursor/skills" ;;
    gemini)    ROOTS="$BASE_DIR/.gemini/skills" ;;
    copilot)   if [ -n "$PROJECT" ]; then ROOTS="$PROJECT/.github/skills"; else ROOTS="$HOME/.copilot/skills"; fi ;;
    windsurf)  if [ -n "$PROJECT" ]; then ROOTS="$PROJECT/.windsurf/skills"; else ROOTS="$HOME/.codeium/windsurf/skills"; fi ;;
    trae)      if [ -n "$PROJECT" ]; then ROOTS="$PROJECT/.trae/skills"
               elif [ -d "$HOME/.trae-cn" ]; then ROOTS="$HOME/.trae-cn/skills"
               else ROOTS="$HOME/.trae/skills"; fi ;;
    all)       ROOTS="" ;;   # all 的复核交给 install.sh 的逐条输出，这里不猜
  esac

  if [ -n "$ROOTS" ]; then
    if [ "$SKILL" = "all" ]; then
      MISSING=""
      for d in "$TOP"/skills/*/; do
        n="$(basename "$d")"
        [ -f "$ROOTS/$n/SKILL.md" ] || MISSING="$MISSING $n"
      done
      [ -z "$MISSING" ] || die 1 "复核失败，以下 skill 没落到 ${ROOTS}：${MISSING}"
      say "  ✓ 全部 skill 均可读回（${ROOTS}）"
    else
      [ -f "$ROOTS/$SKILL/SKILL.md" ] || die 1 "复核失败：$ROOTS/$SKILL/SKILL.md 不存在"
      say "  ✓ $ROOTS/$SKILL/SKILL.md"
    fi
  fi
fi

say ""
say "完成。新装的 skill 通常要**新开一个会话**才会被识别："
say "  · Claude Code / Gemini CLI：会话里输 /skills 可确认"
say "  · 其余宿主：重启或新开对话"
say ""
say "试试触发一句：本次改动帮我按清单分层审一遍（会自动加载 code-review）"
