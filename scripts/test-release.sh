#!/usr/bin/env bash
# release.sh 的回归测试：全程本地 bare 仓库，不访问网络、不碰真实远程。
#
# 用法：./scripts/test-release.sh
#
# 覆盖的是 release.sh 的「可重入」契约——宿主环境重复执行同一条命令、
# 或上一次执行中途失败后重跑，都必须收敛到同一状态而不是报 already exists。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
cleanup() { rm -rf "$T"; }
trap cleanup EXIT

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
has() { if grep -q "$1" "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3"; fail=$((fail+1)); fi; }
no_tag() { if git rev-parse -q --verify "refs/tags/$1" >/dev/null 2>&1; then echo "  ✗ $2"; fail=$((fail+1)); else echo "  ✓ $2"; pass=$((pass+1)); fi; }

git init -q --bare "$T/remote.git"
git clone -q "$T/remote.git" "$T/w" 2>/dev/null
cd "$T/w"
mkdir -p scripts && cp "$SRC/scripts/release.sh" scripts/
printf '# 变更记录\n\n## [repo-v1.0.0] - 2026-01-01\n\n### 新增\n- 第一条测试条目\n\n## [repo-v2.2.2] - 2026-01-02\n\n- 第二条测试条目\n' > CHANGELOG.md
git add -A && git commit -qm init
git push -q -u origin main 2>/dev/null || git push -q -u origin master 2>/dev/null

echo "== 1. 首次创建并推送 =="
./scripts/release.sh repo-v1.0.0 >"$T/1.log" 2>&1; chk 0 $? "exit 0"
has "已创建 annotated tag" "$T/1.log" "提示已创建"
[ "$(git rev-parse repo-v1.0.0^{})" = "$(git rev-parse HEAD)" ] && { echo "  ✓ 指向 HEAD"; pass=$((pass+1)); } || { echo "  ✗ 指向错误"; fail=$((fail+1)); }
git ls-remote --tags origin | grep -q "refs/tags/repo-v1.0.0$" && { echo "  ✓ 远程已有"; pass=$((pass+1)); } || { echo "  ✗ 远程缺失"; fail=$((fail+1)); }
git cat-file -p repo-v1.0.0 | grep -q "repo-v1.0.0: 第一条测试条目" && { echo "  ✓ 消息自动取自 CHANGELOG"; pass=$((pass+1)); } || { echo "  ✗ 消息不对"; fail=$((fail+1)); }

echo "== 2. 重跑同一条命令（模拟宿主重复执行）=="
./scripts/release.sh repo-v1.0.0 >"$T/2.log" 2>&1; chk 0 $? "exit 0（不再报 already exists）"
has "跳过创建" "$T/2.log" "提示跳过创建"
has "远程已同步" "$T/2.log" "提示远程已同步"

echo "== 3. 本地 tag 指向不同提交 =="
git commit -q --allow-empty -m second
./scripts/release.sh repo-v1.0.0 >"$T/3.log" 2>&1; chk 1 $? "exit 1（拒绝移动）"
has "不会移动已存在的 tag" "$T/3.log" "给出解释"

echo "== 4. 远程有同名 tag 指向别的提交 =="
git tag -a repo-v1.0.1 -m "本地 v1.0.1" >/dev/null
git push -q origin refs/tags/repo-v1.0.1
( cd "$T" && git clone -q remote.git other 2>/dev/null && cd other \
  && git -c user.email=o@o -c user.name=o commit -q --allow-empty -m other \
  && git -c user.email=o@o -c user.name=o tag -af repo-v1.0.1 -m "别人的 v1.0.1" >/dev/null \
  && git push -q -f origin refs/tags/repo-v1.0.1 )
./scripts/release.sh repo-v1.0.1 >"$T/4.log" 2>&1; chk 1 $? "exit 1（拒绝覆盖远程）"
has "不会强推覆盖" "$T/4.log" "给出解释"

echo "== 5. --dry-run 不落盘 =="
./scripts/release.sh repo-v2.0.0 --dry-run >"$T/5.log" 2>&1; chk 0 $? "exit 0"
no_tag repo-v2.0.0 "未创建 tag"
has "将创建 annotated tag" "$T/5.log" "报告了计划"

echo "== 6. 参数错误 =="
./scripts/release.sh v1.0.0 >"$T/6.log" 2>&1; chk 2 $? "exit 2（前缀不对）"
./scripts/release.sh repo-v1.0 >"$T/6b.log" 2>&1; chk 2 $? "exit 2（缺段）"
./scripts/release.sh >"$T/6c.log" 2>&1; chk 2 $? "exit 2（无参数）"
./scripts/release.sh repo-v3.0.0 -m >"$T/6d.log" 2>&1; chk 2 $? "exit 2（-m 无值）"

echo "== 7. --no-push 只建本地 =="
./scripts/release.sh repo-v2.1.0 --no-push >"$T/7.log" 2>&1; chk 0 $? "exit 0"
git rev-parse -q --verify refs/tags/repo-v2.1.0 >/dev/null 2>&1 && { echo "  ✓ 本地已建"; pass=$((pass+1)); } || { echo "  ✗ 未建"; fail=$((fail+1)); }
if git ls-remote --tags origin | grep -q repo-v2.1.0; then echo "  ✗ 竟然推了"; fail=$((fail+1)); else echo "  ✓ 未推送"; pass=$((pass+1)); fi

echo "== 8. 远程已同步但本地 tag 被删（重入）=="
git tag -d repo-v2.1.0 >/dev/null
./scripts/release.sh repo-v2.1.0 >"$T/8.log" 2>&1; chk 0 $? "exit 0"
git ls-remote --tags origin | grep -q repo-v2.1.0 && { echo "  ✓ 远程仍在"; pass=$((pass+1)); } || { echo "  ✗ 远程丢了"; fail=$((fail+1)); }

echo "== 9. 本地重建同提交不同消息的 tag =="
git tag -d repo-v2.1.0 >/dev/null
./scripts/release.sh repo-v2.1.0 -m "改了消息" >"$T/9.log" 2>&1; chk 0 $? "exit 0（同提交视为已同步）"
has "保留远程版本" "$T/9.log" "未覆盖远程"

echo "== 10. --at 给历史提交打 =="
FIRST="$(git rev-list --max-parents=0 HEAD | head -1)"
./scripts/release.sh repo-v3.1.0 --at "$FIRST" --no-push >"$T/10.log" 2>&1; chk 0 $? "exit 0"
[ "$(git rev-parse repo-v3.1.0^{})" = "$FIRST" ] && { echo "  ✓ 指向指定提交"; pass=$((pass+1)); } || { echo "  ✗ 指向错误"; fail=$((fail+1)); }

echo ""
echo "release 测试：$pass 通过，$fail 失败"
[ "$fail" = "0" ]
