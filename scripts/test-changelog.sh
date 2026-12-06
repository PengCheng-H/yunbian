#!/usr/bin/env bash
# verify-changelog.py 的回归测试：确认每一类错误都能被抓到。
#
# 为什么必须测「校验器本身」：只断言「合法文件通过」等于没测。
# 一个永远返回 0 的校验器也能让主流程全绿，那门禁就是装饰品。
# 所以每个用例都从一份**合法样本**出发，注入一种具体错误，
# 断言它必须变红、且报错指向正确原因。
#
# 全部在临时目录里跑，不碰仓库文件、不碰网络。

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
V="$REPO_ROOT/scripts/verify-changelog.py"
[ -f "$V" ] || { echo "✗ 找不到 $V"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0
ok()   { echo "  ✓ $1"; pass=$((pass + 1)); }
bad()  { echo "  ✗ $1"; fail=$((fail + 1)); }

# 一份最小但合法的样本：三条条目、倒序、有 bullet、日期真实。
# 用它做基底，避免每个用例都依赖真实仓库内容（那会让测试随仓库变大而漂移）。
seed() {
  cat > "$TMP/c.md" <<'EOF'
# 仓库变更记录

## [repo-v1.1.1] - 2026-01-03

- 第三条要做的事。

## [repo-v1.1.0] - 2026-01-01

- 第二条要做的事。

## [repo-v1.0.0] - 2025-12-31

- 第一条要做的事。
EOF
}

# 不传文件时脚本会去找 git 仓库并连带核对真实 tag，样本是假的会误报。
# 所以所有用例都显式传路径，让 --tag 与 tag 对应检查退出舞台。
run() { python3 "$V" "$TMP/c.md" 2>&1; }

echo "== CHANGELOG 校验器自测 =="

# 0. 样本本身必须通过——否则后面所有"变红"都没有意义
seed
if run >/dev/null; then ok "合法样本通过"; else bad "合法样本竟未通过（基线不成立）"; fi

# 1. 标题缺方括号：release.sh 与建 Release 的脚本都按 `## [..]` 取正文
seed
perl -pi -e 's/^## \[repo-v1\.1\.1\]/## repo-v1.1.1/' "$TMP/c.md"
out="$(run)"
if printf '%s' "$out" | grep -q '标题格式非法'; then ok "标题缺方括号被抓"; else bad "标题缺方括号未被抓"; fi

# 2. 日期是格式正确但日历上不存在的那天
seed
perl -pi -e 's/2026-01-01/2026-02-30/' "$TMP/c.md"
out="$(run)"
if printf '%s' "$out" | grep -q '日期不存在'; then ok "不存在的日期被抓（不只查格式）"; else bad "2 月 30 日未被抓"; fi

# 3. 顺序不是倒序
seed
python3 - "$TMP/c.md" <<'PY'
import sys
p = sys.argv[1]
t = open(p, encoding="utf-8").read()
a = t.index("## [repo-v1.1.1]"); b = t.index("## [repo-v1.1.0]"); c = t.index("## [repo-v1.0.0]")
t = t[:a] + t[b:c] + t[a:b] + t[c:]
open(p, "w", encoding="utf-8").write(t)
PY
out="$(run)"
if printf '%s' "$out" | grep -q '顺序错误'; then ok "非倒序被抓"; else bad "顺序颠倒未被抓"; fi

# 4. 同一条目出现两次
seed
printf '\n## [repo-v1.1.0] - 2026-01-01\n\n- 重复的一条。\n' >> "$TMP/c.md"
out="$(run)"
if printf '%s' "$out" | grep -q '重复条目'; then ok "重复条目被抓"; else bad "重复条目未被抓"; fi

# 5. 条目里没有任何 bullet：release.sh 的 derive_msg() 只认 `^[-*] `
seed
python3 - "$TMP/c.md" <<'PY'
import sys, re
p = sys.argv[1]
out, inside = [], False
for ln in open(p, encoding="utf-8").read().splitlines():
    if ln.startswith("## ["):
        inside = "repo-v1.1.1" in ln
    if inside and re.match(r'^[-*] ', ln):
        continue
    out.append(ln)
open(p, "w", encoding="utf-8").write("\n".join(out))
PY
out="$(run)"
if printf '%s' "$out" | grep -q '没有任何'; then ok "无 bullet 条目被抓（空 tag 消息）"; else bad "空条目未被抓"; fi

# 6. --tag 指向不存在的条目
seed
if python3 "$V" "$TMP/c.md" --tag repo-v9.9.9 >/dev/null 2>&1; then
  bad "--tag 不存在的条目竟返回 0"
else
  ok "--tag 不存在时返回非 0"
fi

# 7. 参数错误必须是 rc=2，不能与「校验失败(1)」混淆
python3 "$V" --tag >/dev/null 2>&1
rc=$?
if [ "$rc" = "2" ]; then ok "--tag 缺值返回 2（与校验失败区分）"; else bad "--tag 缺值返回 $rc，应为 2"; fi

# 8. 文件不存在也是参数类错误
if python3 "$V" "$TMP/does-not-exist.md" >/dev/null 2>&1; then
  bad "不存在的文件竟返回 0"
else
  rc=$?
  if [ "$rc" = "2" ]; then ok "文件不存在返回 2"; else bad "文件不存在返回 $rc，应为 2"; fi
fi

# 9. 「显式传文件」不得拿本仓库的 tag 去要求它。
# 这条容易被写成 bug：早期版本无论传什么文件都去 git tag 比对，
# 于是任何自测样本都会因缺 20 多个 tag 而全红——校验器因此无法被单测。
seed
if run >/dev/null; then
  ok "显式传文件不与仓库 tag 比对（可被单测）"
else
  bad "显式传文件仍在与仓库 tag 比对（自测样本被误判）"
fi

# 10. 反向：校验仓库自身时，tag 覆盖检查必须真的生效。
# 造一个假仓库：只有一个不与样本对应的 tag，断言它必须报「无对应条目」。
FAKE="$TMP/fake"
mkdir -p "$FAKE"
seed
cp "$TMP/c.md" "$FAKE/CHANGELOG.md"
(
  cd "$FAKE" && git init -q . \
    && git -c user.email=t@t -c user.name=t add CHANGELOG.md \
    && git -c user.email=t@t -c user.name=t commit -qm init \
    && git tag repo-v9.9.9
) >/dev/null 2>&1
out="$(cd "$FAKE" && python3 "$V" 2>&1)"
if printf '%s' "$out" | grep -q 'repo-v9.9.9 存在，但 CHANGELOG 没有对应条目'; then
  ok "校验仓库自身时 tag 缺条目被抓（检查真的生效）"
else
  bad "仓库模式下 tag 缺条目未被抓"
fi

# 11. 「最新条目尚无 tag」应放行，但**旧的**条目无 tag 必须报错。
# 这条区分很关键：先写 CHANGELOG 再打 tag 是正常顺序，若把最新条也判错，
# 流程就死锁（想过校验得先有 tag，有 tag 才是发版本身）。
# 反过来若对所有条目都放行，那就等于把 v1.1.7 那种真漏打也一起赦免了。
FAKE2="$TMP/fake2"
mkdir -p "$FAKE2"
cat > "$FAKE2/CHANGELOG.md" <<'EOF'
# 仓库变更记录

## [repo-v1.2.0] - 2026-01-05

- 最新一条，还没打 tag（应放行）。

## [repo-v1.1.0] - 2026-01-01

- 旧的一条，没有 tag 也没有申明（应报错）。
EOF
cp -r "$FAKE/.git" "$FAKE2/.git" 2>/dev/null || (
  cd "$FAKE2" && git init -q . \
    && git -c user.email=t@t -c user.name=t add CHANGELOG.md \
    && git -c user.email=t@t -c user.name=t commit -qm init
) >/dev/null 2>&1
out="$(cd "$FAKE2" && python3 "$V" 2>&1)"
if printf '%s' "$out" | grep -q 'repo-v1.2.0.*尚无 tag'; then
  ok "最新条目无 tag 放行（避免发版流程死锁）"
else
  bad "最新条目无 tag 被误判为错误"
fi
if printf '%s' "$out" | grep -q 'repo-v1.1.0.*未在条目内申明'; then
  ok "旧条目无 tag 仍被抓（真漏打不许赦免）"
else
  bad "旧条目无 tag 未被抓（闸门被放宽过头）"
fi

echo ""
echo "通过：$pass  失败：$fail"
[ "$fail" -eq 0 ] || exit 1
echo "CHANGELOG 校验器自测全部通过"