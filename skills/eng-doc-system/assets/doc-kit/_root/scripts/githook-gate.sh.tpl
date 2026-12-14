#!/usr/bin/env bash
# 流程门禁（git hook）。由 `init_doc_system.py` 装成 .git/hooks/pre-commit 与 pre-push，
# 也可手动 `./scripts/install-hooks.sh` 安装。**不要在项目里改这个文件去放宽规则**——
# 改的是安装源，重装就回来了；要放宽请用下面列出的逃生口环境变量，并在提交信息里写明原因。
#
#   ./scripts/githook-gate.sh pre-commit
#   ./scripts/githook-gate.sh pre-push origin https://example.com/repo.git
#
# 设计口径：只拦「事后无法从历史里分辨」的错。样式、措辞这类能靠 review 发现的，
# 不在这里拦——hook 一吵，人就会加 --no-verify，那就什么都不拦了。
#
# ⚠️ 读提交信息的三个坑（都踩过，症状都是「这条检查形同不存在」）：
#   1. pre-commit 阶段 git **还没写** COMMIT_EDITMSG，读文件读到的是上一次的旧消息。
#      实测：这条检查因此恒真，测试还全绿——最坏的一种失效。
#   2. **有的 git 发行版/外壳根本不传提交信息**：实测某些沙箱环境里 pre-commit
#      收到的参数为空，stdin 也为空，COMMIT_EDITMSG 仍是旧内容。任何"从 git 要消息"
#      的写法在那种环境下都拿不到本次消息。
#   3. pre-push 的 refspec 走 **标准输入**，不是命令行参数。
#
# 所以提交信息走**显式旁路**：`./scripts/commit.sh -m "..."` 把消息写进暂存区的
# `.doc-commit-msg`，hook 从这里读——这是唯一在所有环境下都成立的信道。
# 拿不到任何消息时**只提示不拒绝**：宁可放过，也不能让门禁在正常环境里误杀。
set -uo pipefail

STAGE="${1:-}"
REGISTRY_CANDIDATES="docs/versions/registry.md versions/registry.md"

# ---- 输出：错误必须说清「怎么改」，不能只说「不允许」 ----------------------
die() {
  {
    printf '\n\033[31m✗ 流程门禁拒绝本次操作\033[0m\n'
    printf '  原因：%s\n' "$1"
    shift || true
    for line in "$@"; do printf '  %s\n' "$line"; done
    printf '\n  规则见 AGENTS.md §8（强制，不是建议）。\n\n'
  } >&2
  exit 1
}

note() { printf '  \033[33m!\033[0m %s\n' "$1" >&2; }

in_git() { git rev-parse --git-dir >/dev/null 2>&1 || die "当前目录不是 git 仓库" "在项目根目录运行，或装 hook 前先 git init。"; }

current_branch() {
  local b
  b="$(git symbolic-ref --quiet --short HEAD 2>/dev/null)" || b=""
  printf '%s' "$b"
}

find_registry() {
  local c
  for c in $REGISTRY_CANDIDATES; do
    if [ -f "$c" ]; then printf '%s' "$c"; return 0; fi
  done
  return 1
}

is_protected() {
  case "$1" in main|master) return 0 ;; *) return 1 ;; esac
}

# 提交信息取自哪里：按可信度排序，第一个非空的胜出。
#   1. 暂存区的 .doc-commit-msg —— `./scripts/commit.sh` 写的，唯一在所有环境都成立的.
#   2. git 传入的 $1（部分 git 会传）—— 内容可信，说明来源可信。
#   3. `.git/COMMIT_EDITMSG` —— **往往还是上一次的消息**，只在前面两个都没有时兜底，
#      且调用方应据此降低断言强度（见调用处）。
# 注意 macOS 自带 bash 3.2 的一个坑：`local msg; msg="$(f)"` 会把 f 放到
# **子 shell** 里执行，f 内对全局变量的赋值随之丢失。所以消息来源不能用
# 「函数设全局 + 调用方读全局」，必须由函数**打印**出来（见下面两行）。
commit_message() {
  local staged=".doc-commit-msg"
  if git cat-file -e ":${staged}" 2>/dev/null; then
    printf 'staged\n'
    git cat-file -p ":${staged}" 2>/dev/null
    return 0
  fi
  local f="${1:-}"
  if [ -n "$f" ] && [ -f "$f" ]; then
    local body; body="$(cat "$f" 2>/dev/null)"
    if [ -n "$body" ]; then printf 'git-arg\n%s' "$body"; return 0; fi
  fi
  local rel; rel="$(git rev-parse --git-common-dir 2>/dev/null)/COMMIT_EDITMSG"
  case "$rel" in /*) ;; *) rel="$(pwd)/${rel}" ;; esac
  if [ -f "$rel" ]; then
    local body2; body2="$(cat "$rel" 2>/dev/null)"
    if [ -n "$body2" ]; then printf 'editmsg\n%s' "$body2"; return 0; fi
  fi
  printf 'none\n'
  return 1
}

# ---------------------------------------------------------------- pre-commit
cmd_pre_commit() {
  in_git
  local branch; branch="$(current_branch)"

  # 1) 不允许直接提交到 main / master。
  if is_protected "$branch"; then
    if [ "${ALLOW_MAIN_COMMIT:-0}" = "1" ]; then
      note "ALLOW_MAIN_COMMIT=1：允许在 ${branch} 上提交（请确认提交信息已写明原因）"
    else
      die "你正在 ${branch} 上直接提交" \
        "任何改动（哪怕改一个错别字）都必须走独立分支 + 独立 worktree。" \
        "" \
        "  正确做法：" \
        "    ./scripts/version-claim.sh claim vX.Y.Z --topic \"主题\"" \
        "    ./scripts/version-claim.sh worktree vX.Y.Z" \
        "    cd ../$(basename "$(git rev-parse --show-toplevel)")-vX.Y.Z   # 在里面改、在里面提交" \
        "" \
        "  仅这三类例外可以用逃生口，且必须在提交信息里写明原因：" \
        "    初始化仓库 / 回滚 / 纯 CI 修复" \
        "    ALLOW_MAIN_COMMIT=1 git commit -m \"...\"" \
        "" \
        "  直接提交 main 会让 tag、CHANGELOG、版本号与提交对不上，" \
        "  而且事后无法从历史里分辨哪些提交是绕过去的。"
    fi
  fi

  # 2) 提交信息里必须带版本号，否则 tag 与提交无法互相追溯。
  #    合并提交、revert、fixup!/squash! 不在此列——它们本身不产出新版本。
  #    消息来源见 commit_message()：优先读暂存区的 .doc-commit-msg。
  # 第一行是来源（staged / git-arg / editmsg / none），其余是消息正文。
  local raw msg_src msg
  raw="$(commit_message "$@")"
  msg_src="${raw%%$'\n'*}"
  if [ "$raw" = "$msg_src" ]; then
    msg=""
  else
    msg="${raw#*$'\n'}"
  fi
  if [ -z "$msg" ]; then
    note "读不到本次提交信息（本环境的 git 未把消息传给 hook）——版本号检查本次跳过。"
    note "要让它生效：用 ./scripts/commit.sh -m \"<消息>（vX.Y.Z）\" 提交。"
  elif [ "$msg_src" = "staged" ]; then
    :   # 最可信的一种：本次提交自己带过来的消息
  elif [ "$msg_src" = "git-arg" ]; then
    :   # git 亲自传进来的，同样可信
  else
    note "提交信息取自 COMMIT_EDITMSG，可能是上一次的消息——如需确定性，用 ./scripts/commit.sh"
  fi
  if [ -n "$msg" ]; then
    case "$msg" in
      Merge*|Revert*|"fixup!"*|"squash!"*|"amend!"*|WIP*)
        ;;
      *)
        if [ "${ALLOW_NO_VERSION:-0}" = "1" ]; then
          note "ALLOW_NO_VERSION=1：跳过版本号检查"
        elif ! printf '%s' "$msg" | grep -Eq 'v[0-9]+\.[0-9]+\.[0-9]+'; then
          die "提交信息里没有版本号" \
            "本项目要求提交与版本号一一对应（AGENTS.md §8.2），" \
            "否则事后无法从历史里反查「这次发版对应哪段代码」。" \
            "" \
            "  写法示例：git commit -m \"fix(cli): 修正超时默认值（v1.4.2）\"" \
            "  先占号：  ./scripts/version-claim.sh claim v1.4.2 --topic \"修正超时默认值\"" \
            "" \
            "  即使是修正错别字，也请带版本号——本项目每个提交都对应一个版本。" \
            "  想跳过本检查：ALLOW_NO_VERSION=1 git commit ...（同样要在提交信息里写明原因）"
        fi
        ;;
    esac
  fi

  # 3) 版本注册表必须与改动一起提交（改代码不更新台账，tag 就没有仲裁点）。
  local reg; reg="$(find_registry)" || reg=""
  if [ -n "$reg" ]; then
    local staged; staged="$(git diff --cached --name-only)"
    if [ -n "$staged" ] && ! printf '%s\n' "$staged" | grep -qxF "$reg"; then
      # 只在「看起来是一次版本改动」时提示，不硬拦：hook 没有能力判断意图。
      if printf '%s' "${msg:-}" | grep -Eq 'v[0-9]+\.[0-9]+\.[0-9]+'; then
        note "${reg} 没有一起提交——如果这次是新版本，台账与 tag 会对不上（AGENTS.md §8.2）"
      fi
    fi
  fi

  return 0
}

# ------------------------------------------------------------------ pre-push
cmd_pre_push() {
  in_git
  local reg; reg="$(find_registry)" || reg=""

  # git 通过 stdin 给出待推送的 refspec：<local ref> <local sha> <remote ref> <remote sha>
  local bad_tags="" unknown_refs=""
  while read -r lref lsha rref rsha; do
    [ -n "${lref:-}" ] || continue
    case "$rref" in
      refs/tags/*)
        local tag="${rref#refs/tags/}"
        # 只校验本次新建的 tag（远端还没有的），已存在的不重复校验。
        if [ -n "${rsha:-}" ] && [ "${rsha}" != "0000000000000000000000000000000000000000" ]; then
          continue
        fi
        if [ -n "$reg" ]; then
          if ! grep -qF "$tag" "$reg"; then
            bad_tags="${bad_tags}${bad_tags:+, }${tag}"
          fi
        else
          unknown_refs="${unknown_refs}${unknown_refs:+, }${tag}"
        fi
        ;;
    esac
  done

  if [ -n "$bad_tags" ]; then
    die "推送了未登记的 tag：${bad_tags}" \
      "tag 必须在 ${reg:-docs/versions/registry.md} 里有一行记录，" \
      "否则这个版本号在仲裁点上是「不存在」的，别人可能已占用同一个号。" \
      "" \
      "  补登记：./scripts/version-claim.sh land <tag>" \
      "  体检：  ./scripts/version-claim.sh check"
  fi

  if [ -n "$unknown_refs" ]; then
    note "未找到版本注册表（docs/versions/registry.md），跳过 tag 登记校验：${unknown_refs}"
    note "如果本项目还没接入工程文档体系，请先跑 init_doc_system.py。"
  fi

  # 允许推送的分支名：main/master 只接受 tag 推送（主线提交必须经合并进来）。
  local branch; branch="$(current_branch)"
  if is_protected "$branch" && [ "${ALLOW_PUSH_DIRECT:-0}" != "1" ]; then
    # 检测本次是否只推 tag（无分支 refspec 指向主线）
    local pushed_branch=""
    while read -r lref lsha rref rsha; do
      case "$rref" in
        refs/heads/main|refs/heads/master) pushed_branch="$rref" ;;
      esac
    done
    if [ -n "$pushed_branch" ]; then
      # 若本地 main 与远端 main 之间只有「合并进来的提交」，git 无法在这里区分；
      # 因此这里只提示，不硬拦——硬拦会把正常的发版推送也挡掉。
      note "正在推送 ${pushed_branch}。请确认这些提交都是经 squash 合并进来的，不是直接提交的。"
    fi
  fi

  return 0
}

case "$STAGE" in
  pre-commit)               cmd_pre_commit "${2:-}" ;;
  pre-push)                 cmd_pre_push "$@" ;;
  ""|-h|--help|help)
    printf '用法: %s <pre-commit|pre-push> [args...]\n' "$0"
    printf '由 install-hooks.sh 安装到 .git/hooks/，一般不需要手动调用。\n'
    ;;
  *)
    die "未知阶段：${STAGE}" "支持 pre-commit / pre-push。"
    ;;
esac
