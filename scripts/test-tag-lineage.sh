#!/usr/bin/env bash
# verify.sh §4e「tag 与 main 的祖先关系」的回归测试：全程本地 bare 仓库，
# 不访问网络、不碰真实远程。
#
# 用法：./scripts/test-tag-lineage.sh
#
# 为什么这条断言需要自己的回归测试：
#   §4c 只断言「AGENTS.md 里写了 trunk-based/squash/annotated」——规则存在 ≠ 事实成立。
#   §4e 是唯一真的去读仓库、判断 tag 有没有落在主线上的地方。它一旦失效
#   （比如有人重构时把 merge-base 那行写错），没有任何别的检查会发现，
#   而失效的表现恰好是「全绿」——最坏的一种失灵。
#
# 覆盖四件事（每条都必须成对，否则无脑 exit 0 也能全绿）：
#   ① 干净仓库：全部 tag 在 main 上 → 必须绿；
#   ② 主线上打了新 tag → 必须绿（不能因为"有 tag"就报红）；
#   ③ 游离分支上打 repo-v* tag → 必须红，且输出里点名那个 tag；
#   ④ 游离分支上打**非** repo-v* 号段 tag → 必须绿（号段边界，不得误伤）；
#   ⑤ 浅克隆 → 必须跳过判断（历史不完整时该判断不可信，见 AGENTS.md §3.5）。
set -uo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
cleanup() { rm -rf "$T"; }
trap cleanup EXIT

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

pass=0
failn=0
chk() { if [ "$1" = "$2" ]; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（期望 $1，实际 $2）"; failn=$((failn+1)); fi; }
has() { if printf '%s' "$2" | grep -q -- "$1"; then echo "  ✓ $3"; pass=$((pass+1)); else echo "  ✗ $3（未找到：$1）"; failn=$((failn+1)); fi; }
hasnt() { if printf '%s' "$2" | grep -q -- "$1"; then echo "  ✗ $3（不该出现：$1）"; failn=$((failn+1)); else echo "  ✓ $3"; pass=$((pass+1)); fi; }

# ── 搭一个最小可用的仓库：只要有 skills/ + 一个能跑 §4e 的 verify.sh。
# 直接整仓 clone 会让测试依赖全部历史（慢且脆），这里只放 §4e 需要的东西。
# 但 verify.sh 前半段会遍历 skills/*/，所以还是要放一个最小的 skill 骨架——
# 否则脚本在进入 §4e 之前就 fail 了，测试会永远看不到目标小节。
setup_repo() {
  local d="$1"
  git init -q "$d"
  cd "$d"
  mkdir -p skills/demo/references
  printf 'x\n' > skills/demo/references/r.md
  printf '1\n' > skills/demo/VERSION
  printf 'name: demo\nversion: 1.0.0\n' > skills/demo/SKILL.md
  printf '# c\n' > skills/demo/CHANGELOG.md
  printf 'trunk-based squash annotated\n### 分支与发版线路\n### 分支职责\n| `main` | 主线 |\n### 合并线路\n' > AGENTS.md
  # 只取 §4e 那一段，避免把 1112 行的 deliverable 校验全搬来（那些与本测试无关，
  # 且会因缺文件而提前失败）。抽取方式：从节标题到下一个 `# 5.` 之前。
  mkdir -p scripts
  sed -n '/^# 4e\./,/^# 5\. 模板内部链接/p' "$SRC/scripts/verify.sh" | sed '$d' > "$T/sec4e.sh"
  git add -A >/dev/null 2>&1
  git commit -qm init
  git branch -M main
  # bare 仓库的 HEAD 默认指向 refs/heads/master，而这里的分支是 main。
  # 不把 HEAD 指过去的话，后续 `git clone --depth 1` 会看到「空仓库」
  # 并 clone 出一个没有任何提交和 tag 的目录——浅克隆那组于是拿到
  # 「既没有 main 也没有 tag」的告警路径，断言假绿。这是踩过的坑。
  git init -q --bare "$T/remote-$(basename "$d").git"
  git --git-dir="$T/remote-$(basename "$d").git" symbolic-ref HEAD refs/heads/main
  git remote add origin "$T/remote-$(basename "$d").git"
  git push -q -u origin main
}

# 把 §4e 段落包进一个可执行的壳里（提供它依赖的变量与函数）。
run_sec4e() {
  local repo="$1"
  ( cd "$repo" || exit 1
    set -uo pipefail
    REPO_ROOT="$PWD"
    FAIL=0
    WARN=0
    fail() { echo "  ✗ $*"; FAIL=$((FAIL+1)); }
    warn() { echo "  ! $*"; WARN=$((WARN+1)); }
    ok()   { echo "  ✓ $*"; }
    BASE_SHALLOW="$(git rev-parse --is-shallow-repository 2>/dev/null || echo unknown)"
    # shellcheck disable=SC1090
    . "$T/sec4e.sh"
    echo "FAIL=$FAIL WARN=$WARN"
  )
}

# 同一段逻辑，但强制 CI=true —— 用来验证「CI 上必须跳过」这条。
run_sec4e_ci() {
  local repo="$1"
  ( cd "$repo" || exit 1
    set -uo pipefail
    CI=true
    REPO_ROOT="$PWD"
    FAIL=0
    WARN=0
    fail() { echo "  ✗ $*"; FAIL=$((FAIL+1)); }
    warn() { echo "  ! $*"; WARN=$((WARN+1)); }
    ok()   { echo "  ✓ $*"; }
    BASE_SHALLOW="$(git rev-parse --is-shallow-repository 2>/dev/null || echo unknown)"
    # shellcheck disable=SC1090
    . "$T/sec4e.sh"
    echo "FAIL=$FAIL WARN=$WARN"
  )
}

echo "== ① 干净仓库：全部 tag 在 main 上 =="
setup_repo "$T/a"
git tag -a repo-v1.0.0 -m "v1" >/dev/null
o="$(run_sec4e "$T/a" 2>&1)"
has "1 个 repo-v\* tag" "$o" "①a 判了 1 个 tag（无 tag 时只会告警，不会这行）"
has "祖先链上" "$o" "①b 干净仓库判为祖先链上"
has "FAIL=0" "$o" "①c 错误计数为 0"

echo "== ② 主线上打新 tag 仍应放行 =="
cd "$T/a"
printf 'y\n' > more.txt && git add -A && git commit -qm more
git tag -a repo-v1.0.1 -m "v2" >/dev/null
o="$(run_sec4e "$T/a" 2>&1)"
has "2 个 repo-v\* tag" "$o" "②a 计数为 2"
has "FAIL=0" "$o" "②b main 上的新 tag 不被误判为漂移"

echo "== ③ 游离分支上的 repo-v* tag 必须被点名（这是本条断言存在的理由）=="
cd "$T/a"
git checkout -q -b stray
printf 'z\n' > stray.txt && git add -A && git commit -qm stray
git tag -a repo-v9.9.9 -m "stray" >/dev/null
git checkout -q main
o="$(run_sec4e "$T/a" 2>&1)"
has "repo-v9.9.9" "$o" "③a 点名了漂移的 tag"
has "不在" "$o" "③b 明确判为不在祖先链上"
has "FAIL=1" "$o" "③c 错误计数为 1"

echo "== ④ 非 repo-v* 号段不应被本条误伤 =="
# 独立建仓：若沿用 ③ 那个仓库，里面已经有一个 repo-v9.9.9 漂移 tag，
# 「计数应为 N」的断言会同时受两件事影响（号段过滤 + 已存在的漂移），
# 注入 bug 时也可能凑巧对上数字——实测过：把 `tag -l 'repo-v*'` 改成
# `tag -l`（号段过滤整条失效）后，③④ 共用仓库的版本仍然全绿。
# 每个隐藏依赖都要有自己的最小仓库，否则断言之间会互相掩盖。
setup_repo "$T/b"
cd "$T/b"
git checkout -q -b stray
printf 'z\n' > stray.txt && git add -A && git commit -qm stray
git tag -a docs-v9.9.9 -m "docs stray" >/dev/null
git tag -a other-v9.9.9 -m "other stray" >/dev/null
git checkout -q main
o="$(run_sec4e "$T/b" 2>&1)"
# 先钉住「确实走到了判断逻辑」：只有告警"没有任何 repo-v* tag"时才可能
# 既没报错也没点名——若不钉这一条，实现整个坏掉（比如基准永远为空）
# 时 ④a/④b 会因为"什么都没输出"而假绿。
has "没有任何 repo-v\* tag" "$o" "④a 确实进入了判断逻辑（本仓库无 repo-v* tag，故告警）"
hasnt "docs-v9.9.9" "$o" "④b docs- 号段未被点名"
hasnt "other-v9.9.9" "$o" "④c 其他号段未被点名"
has "FAIL=0" "$o" "④d 号段过滤生效：游离的 docs-/other- tag 不产生错误"

echo "== ⑤ 浅克隆必须跳过判断 =="
# 浅克隆下 merge-base --is-ancestor 会把主线内的老 tag 判成漂移（§3.5 记录的假象）。
# 若这里不跳过，§4e 会在 CI 上天天误报，然后被人关掉。
#
# 必须用 **file:// 协议**，不能用本地路径：`git clone --depth 1 /path/repo`
# 会打印 "warning: --depth is ignored in local clones; use file:// instead."
# 然后给出**完整历史**——于是 is-shallow=false，本组测的根本不是浅克隆形态。
# 这是实测出来的坑，写在这里免得下次又"看起来测了、其实没测"。
git clone -q --depth 1 "file://$T/remote-a.git" "$T/a-shallow" 2>/dev/null
if [ -d "$T/a-shallow/.git" ]; then
  _sh="$(git -C "$T/a-shallow" rev-parse --is-shallow-repository 2>&1)"
  if [ "$_sh" = "true" ]; then
    o="$(run_sec4e "$T/a-shallow" 2>&1)"
    has "跳过祖先关系判断" "$o" "⑤a 浅克隆下明确跳过"
    has "FAIL=0" "$o" "⑤b 浅克隆下不产生误报"
  else
    echo "  ! 未能制造浅克隆形态（is-shallow=${_sh}），本组不计为通过"
    failn=$((failn+1))
  fi
else
  echo "  ! 无法 clone，跳过 ⑤（不静默通过）"
  failn=$((failn+1))
fi

echo "== ⑥ CI 环境必须跳过（本条断言在 CI 里没有成立的前提）=="
# 真实事故：repo-v1.1.44 发布时，由 tag 触发的 CI 双平台齐红。
# 原因不是环境坏了，而是**这条断言在 CI 里根本不该跑**：
# tag 触发的 job 检出的是该 tag 的快照，其中 origin/main 还停在
# 「推送 tag 那一刻」的远端状态（main 的 push 还没被这个 job 看到），
# 于是刚打好的新 tag 相对它成了"未来提交"，被判成漂移。
# 这条断言的正确产地是开发者的完整本地仓库，不是 CI 的单快照。
# 若不钉住这一条，下次有人"修"掉 CI 跳过分支，发版就会再次双平台齐红。
cd "$T/a"
o="$(run_sec4e_ci "$T/a" 2>&1)"
has "CI 环境，跳过祖先关系判断" "$o" "⑥a CI 下明确跳过"
has "FAIL=0" "$o" "⑥b CI 下即使有游离 tag 也不产生错误"
# 反向：非 CI 时同一仓库同一状态下必须仍然报错（证明 ⑥b 不是"永远不报"）
o2="$(run_sec4e "$T/a" 2>&1)"
has "FAIL=1" "$o2" "⑥c 非 CI 时同一仓库仍正确报出那 1 个漂移（跳过只在 CI 生效）"

echo ""
echo "tag-lineage 回归：$pass 通过，$failn 失败"
[ "$failn" -eq 0 ] || exit 1