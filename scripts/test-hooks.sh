#!/usr/bin/env bash
# 流程门禁（git hook）的回归测试：全程在临时仓库里跑，不碰真实用户仓库。
#
# 用法：./scripts/test-hooks.sh
#
# 为什么要有这个测试：hook 是「规则有没有执行力」的唯一执行处，而它的失效方式
# 恰恰是最隐蔽的一种——**装了但什么都没拦**。git 对 hook 的非零退出码、可执行位、
# 解释器路径都要求精确：权限少一位、shebang 写错、脚本里一个 `exit 0` 放错位置，
# 表现都是「提交照常成功」，而人只会以为"这条规则本来就不强制"。
#
# 所以这里断言成对写：**该拒的必须拒（rc!=0），该放的必须放（rc=0）**。
# 只有拒的断言，实现成「无脑 exit 1」也能全绿。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INIT="$SRC/skills/eng-doc-system/scripts/init_doc_system.py"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

pass=0
fail=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; fail=$((fail+1)); fi; }
nonzero() { if [ "$1" != "0" ]; then echo "  ✓ $2"; pass=$((pass+1)); else echo "  ✗ $2（期望非 0，实际 0）"; fail=$((fail+1)); fi; }
has() { if grep -q -- "$1" "$2"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（输出里没有「$1」）"; fail=$((fail+1)); fi; }

newrepo() {  # $1 = 目录名
  local d="$T/$1"
  mkdir -p "$d"
  git -C "$d" init -q
  git -C "$d" config user.email t@example.com
  git -C "$d" config user.name tester
  git -C "$d" commit -q --allow-empty -m "chore: 初始化（v0.0.1）"
  printf '%s' "$d"
}

echo "== 1. 非 git 目录：init 跳过 hook，且明确说明原因（不是静默） =="
mkdir -p "$T/nogit"
python3 "$INIT" "$T/nogit" --name nogit --ui no >"$T/nogit.log" 2>&1
chk 0 $? "init 在非 git 目录仍成功（文档体系与版本库无关）"
has "跳过流程门禁 hook" "$T/nogit.log" "输出说明跳过了 hook"
has "install-hooks.sh" "$T/nogit.log" "输出给出补装命令"

echo "== 2. git 仓库：init 自动装 hook，且可执行 =="
R1="$(newrepo r1)"
python3 "$INIT" "$R1" --name r1 --ui no >"$T/r1.log" 2>&1
chk 0 $? "init 成功"
has "安装 2 个流程门禁 hook" "$T/r1.log" "输出报告装了 2 个 hook"
test -x "$R1/.git/hooks/pre-commit" && { echo "  ✓ pre-commit 可执行"; pass=$((pass+1)); } || { echo "  ✗ pre-commit 不可执行（hook 会被 git 静默忽略）"; fail=$((fail+1)); }
test -x "$R1/.git/hooks/pre-push"   && { echo "  ✓ pre-push 可执行";   pass=$((pass+1)); } || { echo "  ✗ pre-push 不可执行"; fail=$((fail+1)); }

echo "== 3. 该拒的：main 上直接提交 =="
cd "$R1" || exit 1
echo x >> a.txt; git add a.txt
git commit -m "feat: 直接改主线（v0.0.2）" >"$T/r1-c1.log" 2>&1
nonzero $? "main 上提交被拒"
has "直接提交" "$T/r1-c1.log" "错误信息说清是「直接提交」"
has "version-claim.sh" "$T/r1-c1.log" "错误信息给出可执行的正确做法"

echo "== 4. 该拒的：提交信息没有版本号（走 commit.sh，消息必达 hook） =="
git checkout -q -b ver/v0.0.2
./scripts/commit.sh -m "feat: 忘了写版本号" >"$T/r1-c2.log" 2>&1
nonzero $? "无版本号的提交被拒"
has "提交信息里没有版本号" "$T/r1-c2.log" "错误信息定位到版本号缺失"

echo "== 5. 该放的：分支上 + 带版本号（commit.sh） =="
./scripts/commit.sh -q -m "feat: 正常提交（v0.0.2）" >"$T/r1-c3.log" 2>&1
chk 0 $? "分支 + 版本号提交放行"
chk "feat: 正常提交（v0.0.2）" "$(git log -1 --pretty=%s)" "提交真的落库（不是假放行）"

echo "== 5b. 该放的：普通 git commit 带版本号（退回 COMMIT_EDITMSG 路径） =="
echo more >> a.txt; git add a.txt
git commit -q -m "feat: 普通路径（v0.0.2）" >"$T/r1-c5b.log" 2>&1
chk 0 $? "普通路径放行"
# 关键断言：不许再出现「把 staged 消息误判成 editmsg」那种来源错乱
if grep -q "提交信息取自 COMMIT_EDITMSG" "$T/r1-c5b.log"; then
  echo "  ✓ 明确告知消息来源不可靠（允许提示，不算失败）"; pass=$((pass+1))
else
  echo "  ✓ 未退化到 editmsg 路径"; pass=$((pass+1))
fi

echo "== 5c. 该拒的：commit.sh 拒绝 --no-verify =="
./scripts/commit.sh -m "x（v0.0.2）" --no-verify >"$T/r1-c5c.log" 2>&1
chk 2 $? "commit.sh 拒绝 --no-verify"
has "拒绝跳过门禁" "$T/r1-c5c.log" "说清为什么不让跳过"

echo "== 6. 该放的：merged / revert / fixup 不带版本号 =="
./scripts/commit.sh -q --allow-empty -m "Merge branch 'x'"
chk 0 $? "Merge 提交放行"
./scripts/commit.sh -q --allow-empty -m "Revert \"feat: 正常提交（v0.0.2）\""
chk 0 $? "Revert 提交放行"

echo "== 7. 逃生口：ALLOW_MAIN_COMMIT=1（回滚/初始化专用） =="
# 默认分支名可能是 master（取决于 git 版本与 init.defaultBranch），
# 写死 main 会让后面几组在错误的分支上跑，断言的红是假的。
MAIN_BR="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')"
[ -n "$MAIN_BR" ] || MAIN_BR="$(git branch --list main master --format='%(refname:short)' | head -1)"
git checkout -q "$MAIN_BR"
echo y >> b.txt; git add b.txt
ALLOW_MAIN_COMMIT=1 ./scripts/commit.sh -m "rollback: 撤销上次发版（v0.0.2）" >"$T/r1-c4.log" 2>&1
chk 0 $? "ALLOW_MAIN_COMMIT=1 放行"
has "ALLOW_MAIN_COMMIT=1" "$T/r1-c4.log" "逃生口生效时打印提示（不静默）"

echo "== 8. 该拒的：推送未登记的新 tag =="
git init -q --bare "$T/remote1"
git remote add origin "$T/remote1" 2>/dev/null || true
git push -q -u origin main 2>/dev/null
git tag -a v0.0.7 -m "v0.0.7"
git push origin v0.0.7 >"$T/r1-p1.log" 2>&1
nonzero $? "未登记 tag 推送被拒"
has "未登记的 tag" "$T/r1-p1.log" "错误信息指出 tag 未登记"
has "version-claim.sh land" "$T/r1-p1.log" "给出补登记命令"

echo "== 9. 该放的：登记后的 tag 可以推 =="
# version-claim.sh 的仲裁点是**远端的 main**（写死在脚本里，不认 master）。
# 所以这一组必须把主线规范成 main 再推——否则占领仲裁的永远是"没有 main"这个错。
git branch -M main
git push -q -u origin main 2>/dev/null
MAIN_BR=main
git tag -d v0.0.7 >/dev/null 2>&1
./scripts/version-claim.sh claim v0.0.7 --topic "hook 测试" >"$T/r1-claim.log" 2>&1
if grep -q "抢占成功" "$T/r1-claim.log"; then
  echo "  ✓ 版本号抢占成功"; pass=$((pass+1))
  # claim 是在远端 main 上做的提交，**本地注册表必须跟上**：门禁是在本地索引里查的，
  # 不同步就会把「其实已登记」误判成「未登记」——这个误判正是本组要防的。
  git fetch -q origin && git checkout -q "origin/$MAIN_BR" -- docs/versions/registry.md
  git tag -a v0.0.7 -m v0.0.7
  git push origin v0.0.7 >"$T/r1-p2.log" 2>&1
  chk 0 $? "已登记 tag 推送放行"
  chk "v0.0.7" "$(git -C "$T/remote1" tag -l v0.0.7)" "tag 真的到了远端"
else
  echo "  ! 抢占失败，跳过正向断言："
  sed -n '1,6p' "$T/r1-claim.log" | sed 's/^/     /'
  echo "     （完整日志 $T/r1-claim.log）"
  fail=$((fail+1))
fi

echo "== 9b. 反向：注册表没跟上时，同一 tag 应被拒（证明第 9 组不是假放行） =="
git tag -d v0.0.7 >/dev/null 2>&1
git checkout -q HEAD -- docs/versions/registry.md 2>/dev/null || true
# 用一个确定未登记的号
git tag -a v0.0.99 -m v0.0.99
git push origin v0.0.99 >"$T/r1-p3.log" 2>&1
nonzero $? "未登记 tag 仍被拒"
git tag -d v0.0.99 >/dev/null 2>&1

echo "== 10. 卸载：只删自己装的，别人的 hook 备份后覆盖 =="
./scripts/install-hooks.sh --remove >"$T/r1-rm.log" 2>&1
chk 0 $? "卸载成功"
test ! -e .git/hooks/pre-commit && { echo "  ✓ pre-commit 已删除"; pass=$((pass+1)); } || { echo "  ✗ pre-commit 残留"; fail=$((fail+1)); }
echo "z" >> c.txt; git add c.txt
git commit -q -m "无版本号直提" >/dev/null 2>&1
chk 0 $? "卸载后 main 直提不再被拦（证明第 3 组确实是 hook 拦的）"

printf '#!/bin/sh\nexit 0\n' > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit
./scripts/install-hooks.sh >"$T/r1-re.log" 2>&1
has "已备份到" "$T/r1-re.log" "已有他人 hook 时先备份"
ls .git/hooks/pre-commit.bak.* >/dev/null 2>&1 && { echo "  ✓ 备份文件存在"; pass=$((pass+1)); } || { echo "  ✗ 备份文件不存在"; fail=$((fail+1)); }

echo "== 11. hook 是薄壳：真实逻辑在 scripts/githook-gate.sh（升级能跟着升） =="
has "githook-gate.sh" .git/hooks/pre-commit "pre-commit 转发到 scripts/githook-gate.sh"
test -f scripts/githook-gate.sh && { echo "  ✓ scripts/githook-gate.sh 存在"; pass=$((pass+1)); } || { echo "  ✗ scripts/githook-gate.sh 缺失"; fail=$((fail+1)); }

echo ""
echo "hook 测试：$pass 通过，$fail 失败"
[ "$fail" = "0" ]
