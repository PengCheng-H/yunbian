#!/usr/bin/env bash
# 在门禁下提交。用法与 `git commit` 一致，多了一个必要动作：**把消息告诉 hook**。
#
#   ./scripts/commit.sh -m "feat(cli): 修正超时默认值（v1.4.2）"
#   ./scripts/commit.sh -m "docs: 补 ADR（docs-v1.3.0）" -- docs/adr/
#   ./scripts/commit.sh -m "..." -a            # 同 git commit -a
#
# 为什么要有这个壳：pre-commit 执行时 git **还没有**把本次消息写进 COMMIT_EDITMSG，
# 而某些环境（实测包括部分沙箱化终端）连消息参数都不传给 hook。于是门禁里的
# 「提交信息必须带版本号」这条，用 `git commit -m` 时根本拿不到消息——它只能
# 退化成一句提示，或者更糟：恒真（读到上一次的旧消息）而测试全绿。
#
# 本脚本的做法：把消息写进 `.doc-commit-msg` 并 `git add` 进暂存区，
# hook 从索引里读（`git cat-file -p :.doc-commit-msg`，见 githook-gate.sh 的
# commit_message）。提交时用 `--no-verify` 之外的正常路径调用 git commit，
# 由 git 把暂存区里那份内容一起提交——所以它**会**进这一个提交。
# 下一个提交会把它替换掉，它不会累积；要清掉见下面 --clean 的说明。
#
# 备选（不想让它在历史里出现）：直接 `git commit -m`，hook 会退回读
# COMMIT_EDITMSG，并打印「提交信息来自 editmsg」。此时版本号检查在这种 git 下
# 可能读到旧消息——所以**默认用本脚本**。
set -uo pipefail

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "✗ 不是 git 仓库：$(pwd)" >&2
  exit 1
fi

STAMP_FILE=".doc-commit-msg"
cleanup() { rm -f "$STAMP_FILE"; }
trap cleanup EXIT

# ---- 取消息：从 -m / -F / --message 里找，找不到就拦下来 -----------------
MSG=""
ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -m|--message)
      [ $# -ge 2 ] || { echo "✗ -m 后面缺消息" >&2; exit 2; }
      MSG="${MSG:+$MSG$'\n'}$2"; shift 2 ;;
    -m=*|--message=*)
      MSG="${MSG:+$MSG$'\n'}${1#*=}"; shift ;;
    -F|--file)
      [ $# -ge 2 ] || { echo "✗ -F 后面缺文件" >&2; exit 2; }
      MSG="$(cat "$2")"; shift 2 ;;
    --no-verify|-n)
      echo "✗ 拒绝跳过门禁（--no-verify）。" >&2
      echo "  确需绕过请说明原因，并用：ALLOW_MAIN_COMMIT=1 / ALLOW_NO_VERSION=1 显式声明。" >&2
      exit 2 ;;
    *)
      ARGS+=("$1"); shift ;;
  esac
done

if [ -z "$MSG" ]; then
  echo "✗ 没有提交消息。" >&2
  echo "  用法：./scripts/commit.sh -m \"<type>(<scope>): <描述>（vX.Y.Z）\"" >&2
  echo "  为什么不直接用 git commit：pre-commit 时 git 还没写 COMMIT_EDITMSG，" >&2
  echo "  门禁读不到本次消息，版本号检查会失效（详见 AGENTS.md §8.3）。" >&2
  exit 2
fi

# 消息里的版本号：有则提示对上了，没有则提前提示（hook 会拒，这里先说清楚为什么）
if printf '%s' "$MSG" | grep -Eq 'v[0-9]+\.[0-9]+\.[0-9]+'; then
  :
else
  case "$MSG" in
    Merge*|Revert*|"fixup!"*|"squash!"*) ;;
    *)
      echo "  ! 消息里没有版本号（vX.Y.Z）。pre-commit 会拒绝；" >&2
      echo "    如确属无需版本号的杂项：ALLOW_NO_VERSION=1 ./scripts/commit.sh -m \"...\"" >&2
      ;;
  esac
fi

# hook 的提示走 stderr、git 的报告走 stderr：合流后再输出，才看得到「为什么被拒」。
# 22>&1 原来漏了——于是被拒时屏幕上只剩 git 那句 "nothing added"，
# 真正的拒绝理由（在 hook 里）被静默吞掉。**失败必须说得出原因**。
exec 2>&1

printf '%s\n' "$MSG" > "$STAMP_FILE"
git add -f "$STAMP_FILE" 2>/dev/null || true

# 用 -m 传同样内容：这样即便 hook 读到了 git 侧的消息，两边也一致，不会打架。
git commit -m "$MSG" "${ARGS[@]+"${ARGS[@]}"}"
rc=$?

# 提交成功时暂存区已经不含它了；失败时 cleanup 会删掉工作区那份，
# 但索引里可能还留着——显式撤出，避免下一次提交把它带进版本库。
if [ $rc -ne 0 ]; then
  git rm -q --cached --ignore-unmatch "$STAMP_FILE" >/dev/null 2>&1 || true
fi
exit $rc
